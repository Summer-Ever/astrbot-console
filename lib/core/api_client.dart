import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'http_client.dart' as http_factory;

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.notAstrBot = false});

  final String message;
  final int? statusCode;

  /// 响应看起来不是 AstrBot（例如同域网关），应视为线路不可用而非业务错误。
  final bool notAstrBot;

  bool get isUnauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

/// 探测结果：确认是 AstrBot / 响应了但不是 AstrBot / 连不上。
enum ProbeResult { ok, notAstrBot, unreachable }

class AuthExpiredException extends ApiException {
  AuthExpiredException([super.message = '登录已失效，请重新登录'])
      : super(statusCode: 401);
}

/// 解析 SSE 数据块。AstrBot 的 /logs/live 每帧格式为:
/// `id: <ts>` / `data: {json}` / 空行结尾。
class SseParser {
  String _buffer = '';

  List<Map<String, String>> add(String chunk) {
    _buffer += chunk.replaceAll('\r\n', '\n');
    final events = <Map<String, String>>[];
    var index = _buffer.indexOf('\n\n');
    while (index >= 0) {
      final raw = _buffer.substring(0, index);
      _buffer = _buffer.substring(index + 2);
      final event = _parseFrame(raw);
      if (event != null) events.add(event);
      index = _buffer.indexOf('\n\n');
    }
    return events;
  }

  Map<String, String>? _parseFrame(String raw) {
    if (raw.trim().isEmpty) return null;
    String? id;
    final data = StringBuffer();
    for (final line in raw.split('\n')) {
      if (line.startsWith(':')) continue;
      if (line.startsWith('id:')) {
        id = line.substring(3).trim();
      } else if (line.startsWith('data:')) {
        if (data.isNotEmpty) data.write('\n');
        data.write(line.substring(5).trimLeft());
      }
    }
    if (data.isEmpty) return null;
    return {'id': id ?? '', 'data': data.toString()};
  }
}

class AstrBotApi {
  AstrBotApi({http.Client? client}) : _client = client ?? http_factory.createHttpClient();

  final http.Client _client;
  String baseUrl = '';
  String token = '';

  /// 传输层失败（超时、连接被关闭等）时回调，返回 true 表示已切到可用线路，
  /// 随后会自动重试一次；HTTP 业务错误不会触发。
  Future<bool> Function()? onConnectionLost;

  static const _timeout = Duration(seconds: 15);

  static String normalizeBaseUrl(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return value;
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      value = 'http://$value';
    }
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  /// 备用链接仅支持 IPv4：拒绝 IPv6 字面量（含 [::1] 形式），
  /// 避免在不通 IPv6 的网络里连接超时。
  static bool isIPv6Literal(String raw) {
    var host = raw.trim();
    if (host.startsWith('http://') || host.startsWith('https://')) {
      final parsed = Uri.tryParse(host);
      if (parsed == null) return false;
      host = parsed.host;
    } else {
      final slash = host.indexOf('/');
      if (slash >= 0) host = host.substring(0, slash);
      final colon = host.lastIndexOf(':');
      if (colon > 0 && !host.startsWith('[')) host = host.substring(0, colon);
    }
    return host.contains(':') || host.contains('[');
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl/api/v1$path').replace(queryParameters: query);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> _decode(http.Response response) async {
    final text = utf8.decode(response.bodyBytes);
    Map<String, dynamic> body;
    try {
      body = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      if (response.statusCode >= 400) {
        throw ApiException('服务端返回异常（HTTP ${response.statusCode}）',
            statusCode: response.statusCode);
      }
      throw ApiException('服务端返回了无法解析的数据');
    }
    final status = body['status'];
    if (response.statusCode >= 400 || status == 'error') {
      // 只有 AstrBot 自身的错误响应才算登录失效；同域其它服务（如网关）的 401
      // 不应触发登出，按普通业务错误处理，交给线路切换逻辑。
      final isAstrBotError = body.containsKey('status') || body.containsKey('data');
      final message = (body['message'] ??
              (body['error'] is Map
                  ? (body['error'] as Map)['message']
                  : null) ??
              '请求失败')
          .toString();
      if (response.statusCode == 401 && isAstrBotError) {
        throw AuthExpiredException(message);
      }
      throw ApiException(
        message,
        statusCode: response.statusCode,
        notAstrBot: !isAstrBotError,
      );
    }
    final data = body['data'];
    final message = body['message'];
    final normalized = data is Map<String, dynamic> ? data : {'value': data};
    if (message is String && message.isNotEmpty) {
      normalized.putIfAbsent('message', () => message);
    }
    return normalized;
  }

  /// 传输层失败时尝试让上层切换线路；切换成功则返回 true，可重试一次。
  Future<bool> _tryFailover() async {
    final hook = onConnectionLost;
    if (hook == null) return false;
    try {
      return await hook();
    } catch (_) {
      return false;
    }
  }

  /// 统一执行一次请求，失败时按需切换线路并重试一次。
  /// - 超时/传输异常：切换线路后重试
  /// - 非 AstrBot 响应（notAstrBot）：视为线路错误，切换后重试
  /// - 其它业务错误 / 登录失效：直接抛出，不重试
  Future<Map<String, dynamic>> _run(
      Future<http.Response> Function() attempt) async {
    Future<Map<String, dynamic>> once() async {
      try {
        return _decode(await attempt());
      } on TimeoutException {
        throw ApiException('连接超时，请检查地址与网络');
      } on ApiException {
        rethrow;
      } catch (e) {
        throw ApiException('无法连接服务器：$e');
      }
    }

    try {
      return await once();
    } on AuthExpiredException {
      rethrow;
    } on ApiException catch (e) {
      final recoverable = e.notAstrBot ||
          e.statusCode == null; // 无状态码通常来自传输层包装
      if (!recoverable) rethrow;
      if (!await _tryFailover()) rethrow;
      return once();
    }
  }

  Future<Map<String, dynamic>> _get(String path,
      [Map<String, String>? query, Duration? timeout]) {
    return _run(() => _client
        .get(_uri(path, query), headers: _headers)
        .timeout(timeout ?? _timeout));
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    Duration? timeout,
  }) {
    return _run(() async {
      final request = http.Request(method, _uri(path, query))
        ..headers.addAll(_headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed =
          await _client.send(request).timeout(timeout ?? _timeout);
      return http.Response.fromStream(streamed);
    });
  }

  Future<String> login({
    required String username,
    required String password,
    String? totpCode,
    Duration? timeout,
  }) async {
    final body = <String, dynamic>{
      'username': username,
      'password': password,
    };
    if (totpCode != null && totpCode.trim().isNotEmpty) {
      body['totp_code'] = totpCode.trim();
    }
    final data = await _send('POST', '/auth/login', body: body, timeout: timeout);
    final value = data['token'];
    if (value is! String || value.isEmpty) {
      throw ApiException('登录响应缺少 token');
    }
    token = value;
    return value;
  }

  Future<List<Map<String, dynamic>>> plugins({Duration? timeout}) async {
    final data = await _get('/plugins', null, timeout);
    final raw = data['value'];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
    }
    return const [];
  }

  Future<void> setPluginEnabled(String pluginId, bool enabled) async {
    await _send('PATCH', '/plugins/$pluginId/enabled', body: {'enabled': enabled});
  }

  Future<String> reloadPlugin(String pluginId) async {
    final data = await _send('POST', '/plugins/$pluginId/reload');
    return (data['message'] ?? '已触发重载').toString();
  }

  Future<PluginConfig> pluginConfig(String pluginId) async {
    final data = await _get('/plugins/config', {'plugin_id': pluginId});
    return PluginConfig.fromJson(pluginId, data);
  }

  Future<String> savePluginConfig(
      String pluginId, Map<String, dynamic> config) async {
    final data = await _send('PUT', '/plugins/config', body: {
      'plugin_id': pluginId,
      'config': config,
    });
    return (data['message'] ?? '保存成功').toString();
  }

  /// 轻量健康探测：访问未鉴权的 setup-status。
  /// 必须确认对方确实是 AstrBot（返回 status=ok 且带 setup_required 字段），
  /// 否则像 Magpie 网关这类同域服务返回 401 也会被误判为“可用”。
  Future<bool> probe(String baseUrl,
          {Duration timeout = const Duration(seconds: 3)}) async =>
      (await probeDetail(baseUrl, timeout: timeout)) == ProbeResult.ok;

  /// 带原因的健康探测：区分「可达且是 AstrBot」「响应了但不是 AstrBot」
  /// 「连不上」三种情况，便于保存链接时给出准确提示。
  Future<ProbeResult> probeDetail(String baseUrl,
      {Duration timeout = const Duration(seconds: 3)}) async {
    final normalized = normalizeBaseUrl(baseUrl);
    if (normalized.isEmpty) return ProbeResult.unreachable;
    try {
      final response = await _client
          .get(Uri.parse('$normalized/api/v1/auth/setup-status'),
              headers: const {'Accept': 'application/json'})
          .timeout(timeout);
      final text = utf8.decode(response.bodyBytes);
      Map<String, dynamic>? body;
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) body = decoded;
      } catch (_) {
        // 非 JSON，稍后按不可达处理
      }
      final isAstrBot = body != null &&
          body['status'] == 'ok' &&
          body['data'] is Map &&
          (body['data'] as Map).containsKey('setup_required');
      if (response.statusCode == 200 && isAstrBot) return ProbeResult.ok;
      // 响应是 JSON 但不是 AstrBot 结构（如网关的 error 体）→ 填错了地址
      if (body != null &&
          !body.containsKey('status') &&
          !body.containsKey('data')) {
        return ProbeResult.notAstrBot;
      }
      if (response.statusCode >= 400 && response.statusCode < 500) {
        return ProbeResult.notAstrBot;
      }
      return ProbeResult.unreachable;
    } catch (_) {
      return ProbeResult.unreachable;
    }
  }

  Future<List<Map<String, dynamic>>> logHistory() async {
    final data = await _get('/logs/history');
    final raw = data['logs'];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
    }
    return const [];
  }

  Stream<Map<String, dynamic>> liveLogs({String? lastEventId}) async* {
    Future<http.StreamedResponse> connect() {
      final request = http.Request('GET', _uri('/logs/live'))
        ..headers.addAll({
          ..._headers,
          'Accept': 'text/event-stream',
          'Cache-Control': 'no-cache',
          // 代理层（Cloudflare 等）若对 SSE 做 gzip/Brotli 会积攒缓冲甚至收不到数据，
          // 强制要求不压缩，保证事件逐条到达。
          'Accept-Encoding': 'identity',
          'Connection': 'keep-alive',
          if (lastEventId != null && lastEventId.isNotEmpty)
            'Last-Event-ID': lastEventId,
        });
      return _client.send(request);
    }

    http.StreamedResponse streamed;
    try {
      streamed = await connect();
    } on ApiException {
      rethrow;
    } catch (e) {
      // 流的连接阶段失败时也尝试切换线路并重连一次。
      if (await _tryFailover()) {
        streamed = await connect();
      } else {
        throw ApiException('日志流连接失败：$e');
      }
    }
    if (streamed.statusCode == 401) {
      throw AuthExpiredException();
    }
    if (streamed.statusCode >= 400) {
      throw ApiException('日志流连接失败（HTTP ${streamed.statusCode}）',
          statusCode: streamed.statusCode);
    }
    final parser = SseParser();
    await for (final chunk in streamed.stream.transform(utf8.decoder)) {
      for (final event in parser.add(chunk)) {
        try {
          final payload = jsonDecode(event['data']!) as Map<String, dynamic>;
          if (payload['type'] == 'log') {
            if ((event['id'] ?? '').isNotEmpty) {
              payload['event_id'] = event['id'];
            }
            yield payload;
          }
        } catch (_) {
          // 忽略无法解析的帧
        }
      }
    }
  }

  void close() => _client.close();
}

class PluginConfig {
  PluginConfig({
    required this.pluginId,
    required this.config,
    required this.schemaItems,
    this.logLevel,
  });

  final String pluginId;
  final Map<String, dynamic> config;
  final Map<String, dynamic> schemaItems;
  final String? logLevel;

  factory PluginConfig.fromJson(String pluginId, Map<String, dynamic> data) {
    final metadata = data['metadata'];
    var items = <String, dynamic>{};
    if (metadata is Map && metadata[pluginId] is Map) {
      final entry = metadata[pluginId] as Map;
      if (entry['items'] is Map) {
        items = (entry['items'] as Map).cast<String, dynamic>();
      }
    }
    final rawConfig = data['config'];
    return PluginConfig(
      pluginId: pluginId,
      config: rawConfig is Map
          ? rawConfig.map((k, v) => MapEntry(k.toString(), v))
          : <String, dynamic>{},
      schemaItems: items,
      logLevel: data['log_level']?.toString(),
    );
  }
}
