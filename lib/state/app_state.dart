import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/storage.dart';

enum ConnectionStatus { idle, checking, connected }

enum LinkMode { primary, backup }

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState() {
    api = AstrBotApi();
    // 业务请求传输失败时立即探测并切到可用线路，成功后由 API 自动重试一次。
    api.onConnectionLost = _recoverForRetry;
  }

  late final AstrBotApi api;
  final AppStorage storage = AppStorage();

  ConnectionStatus status = ConnectionStatus.idle;
  String primaryUrl = '';
  String backupUrl = '';
  String activeUrl = '';
  LinkMode linkMode = LinkMode.primary;
  String username = '';
  String? error;
  ThemeMode themeMode = ThemeMode.system;

  int probeIntervalSec = 30;
  bool probing = false;
  bool? primaryReachable;
  bool? backupReachable;
  DateTime? lastProbeAt;

  /// 主链接（内网）3 秒无响应即回落，备用链接（外网）给 10 秒。
  static const primaryTimeout = Duration(seconds: 3);
  static const backupTimeout = Duration(seconds: 10);

  /// 线路切换后通知外部（如日志 SSE 需要重新连接新地址）。
  VoidCallback? onActiveUrlChanged;

  Timer? _probeTimer;
  bool _resumed = true;
  bool _disposed = false;

  bool get isConnected => status == ConnectionStatus.connected;

  /// 当前实际使用的地址，供界面展示。
  String get serverUrl => activeUrl.isNotEmpty ? activeUrl : primaryUrl;

  /// 按主机地址判断当前连接走的是内网还是外网。
  String get activeScope => linkScope(serverUrl);

  /// 私有网段 / localhost / .local 视为内网，其余视为外网。
  static String linkScope(String url) {
    final value = url.trim();
    if (value.isEmpty) return '';
    final parsed =
        Uri.tryParse(value.contains('://') ? value : 'http://$value');
    final host = parsed?.host ?? '';
    if (host.isEmpty) return '';
    if (host == 'localhost' || host.endsWith('.local')) return '内网';
    final parts = host.split('.');
    if (parts.length == 4) {
      final octets = parts.map(int.tryParse).toList();
      if (octets.every((e) => e != null && e >= 0 && e <= 255)) {
        final a = octets[0]!;
        final b = octets[1]!;
        final isPrivate = a == 10 ||
            a == 127 ||
            (a == 192 && b == 168) ||
            (a == 172 && b >= 16 && b <= 31) ||
            (a == 169 && b == 254);
        if (isPrivate) return '内网';
      }
    }
    return '外网';
  }

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    status = ConnectionStatus.checking;
    notifyListeners();

    final savedMode = await storage.readThemeMode();
    themeMode = switch (savedMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    primaryUrl = await storage.readPrimaryUrl() ??
        await storage.readServerUrl() ??
        '';
    backupUrl = await storage.readBackupUrl() ?? '';
    probeIntervalSec = (await storage.readProbeInterval()).clamp(5, 120);
    username = await storage.readUsername() ?? '';
    final token = await storage.readToken();
    if (primaryUrl.isEmpty || token == null || token.isEmpty) {
      status = ConnectionStatus.idle;
      notifyListeners();
      return;
    }

    final candidates = <(String, LinkMode)>[
      if (primaryUrl.isNotEmpty) (primaryUrl, LinkMode.primary),
      if (backupUrl.isNotEmpty) (backupUrl, LinkMode.backup),
    ];
    for (final (url, mode) in candidates) {
      api
        ..baseUrl = url
        ..token = token;
      try {
        await api.plugins(
          timeout: mode == LinkMode.primary ? primaryTimeout : backupTimeout,
        );
        activeUrl = url;
        linkMode = mode;
        status = ConnectionStatus.connected;
        break;
      } on AuthExpiredException {
        await storage.clearToken();
        status = ConnectionStatus.idle;
        notifyListeners();
        return;
      } catch (_) {
        // 尝试下一个候选地址
      }
    }
    if (status != ConnectionStatus.connected) {
      status = ConnectionStatus.idle;
      error = '无法连接到服务器，请检查网络后重试';
    } else {
      _syncProbeTimer();
      unawaited(checkLinks());
    }
    notifyListeners();
  }

  Future<bool> login({
    required String serverUrl,
    String backupUrl = '',
    required String username,
    required String password,
    String? totpCode,
    required bool rememberPassword,
  }) async {
    error = null;
    status = ConnectionStatus.checking;
    notifyListeners();

    final primary = AstrBotApi.normalizeBaseUrl(serverUrl);
    final backup = AstrBotApi.normalizeBaseUrl(backupUrl);
    if (backup.isNotEmpty && AstrBotApi.isIPv6Literal(backup)) {
      status = ConnectionStatus.idle;
      error = '备用链接仅支持 IPv4，请填写 IPv4 地址或域名';
      notifyListeners();
      return false;
    }
    final candidates = <(String, LinkMode)>[
      if (primary.isNotEmpty) (primary, LinkMode.primary),
      if (backup.isNotEmpty && backup != primary) (backup, LinkMode.backup),
    ];

    String? token;
    String? usedUrl;
    LinkMode usedMode = LinkMode.primary;
    ApiException? lastError;
    for (final (url, mode) in candidates) {
      api
        ..baseUrl = url
        ..token = '';
      try {
        token = await api.login(
          username: username,
          password: password,
          totpCode: totpCode,
          timeout: mode == LinkMode.primary ? primaryTimeout : backupTimeout,
        );
        usedUrl = url;
        usedMode = mode;
        break;
      } on AuthExpiredException catch (e) {
        // 凭据错误时不再尝试备用地址
        lastError = e;
        break;
      } on ApiException catch (e) {
        lastError = e;
      }
    }

    if (token == null || usedUrl == null) {
      status = ConnectionStatus.idle;
      error = lastError?.message ?? '无法连接到服务器';
      notifyListeners();
      return false;
    }

    primaryUrl = primary;
    this.backupUrl = backup;
    activeUrl = usedUrl;
    linkMode = usedMode;
    this.username = username.trim();
    await storage.saveConnection(
      serverUrl: primary,
      backupUrl: backup,
      username: this.username,
      rememberPassword: rememberPassword,
    );
    await storage.saveToken(token);
    await storage.savePassword(rememberPassword ? password : null);
    status = ConnectionStatus.connected;
    _syncProbeTimer();
    unawaited(checkLinks());
    notifyListeners();
    return true;
  }

  /// 保存主/备链接，并按当前可达性决定是否切换线路。
  /// 备用链接仅支持 IPv4。
  /// 仅当对方明确响应但「不是 AstrBot」时才拒绝（多半是填错服务）；
  /// 单纯连不上（如在外网连内网地址）允许保存，由探测/切换逻辑后续处理。
  Future<String?> updateLinks({
    required String primary,
    required String backup,
  }) async {
    final normalizedPrimary = AstrBotApi.normalizeBaseUrl(primary);
    final normalizedBackup = AstrBotApi.normalizeBaseUrl(backup);
    if (normalizedPrimary.isEmpty) {
      return '请填写主链接地址';
    }
    if (normalizedBackup.isNotEmpty &&
        AstrBotApi.isIPv6Literal(normalizedBackup)) {
      return '备用链接仅支持 IPv4，请填写 IPv4 地址或域名';
    }
    if (normalizedPrimary == normalizedBackup) {
      return '备用链接不能与主链接相同';
    }

    final primaryProbe =
        await api.probeDetail(normalizedPrimary, timeout: primaryTimeout);
    if (primaryProbe == ProbeResult.notAstrBot) {
      return '主链接响应了但不是 AstrBot 服务，请检查地址（例如是否误填了网关域名）';
    }
    if (normalizedBackup.isNotEmpty) {
      final backupProbe =
          await api.probeDetail(normalizedBackup, timeout: backupTimeout);
      if (backupProbe == ProbeResult.notAstrBot) {
        return '备用链接响应了但不是 AstrBot 服务，请检查地址（例如是否误填了网关域名）';
      }
    }

    primaryUrl = normalizedPrimary;
    backupUrl = normalizedBackup;
    await storage.saveLinks(primaryUrl: primaryUrl, backupUrl: backupUrl);
    notifyListeners();
    await checkLinks();
    return null;
  }

  Future<void> setProbeInterval(int seconds) async {
    probeIntervalSec = seconds.clamp(5, 120);
    notifyListeners();
    _restartProbeTimer();
    _saveIntervalDebounced();
  }

  /// 拖拽中只更新显示值，松手后再重启定时器并持久化。
  void previewProbeInterval(int seconds) {
    final value = seconds.clamp(5, 120);
    if (value == probeIntervalSec) return;
    probeIntervalSec = value;
    notifyListeners();
  }

  Timer? _saveTimer;

  void _saveIntervalDebounced() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      storage.saveProbeInterval(probeIntervalSec);
    });
  }

  /// 探测主/备链接并按规则切换线路：
  /// 主链接 3 秒超时即视为不可用，随后给备用链接 10 秒；
  /// 主链接可用时不探测备用，每轮通常只有 1 个轻量请求。
  Future<void> checkLinks({bool allowSwitch = true}) async {
    if (probing || primaryUrl.isEmpty) return;
    probing = true;
    notifyListeners();
    try {
      final primaryUp = await api.probe(primaryUrl, timeout: primaryTimeout);
      bool? backupUp;
      if (!primaryUp && backupUrl.isNotEmpty) {
        backupUp = await api.probe(backupUrl, timeout: backupTimeout);
      }
      primaryReachable = primaryUp;
      backupReachable = backupUp;
      lastProbeAt = DateTime.now();

      if (allowSwitch && isConnected) {
        if (primaryUp) {
          if (activeUrl != primaryUrl) {
            await _switchTo(primaryUrl, LinkMode.primary);
          }
        } else if (backupUp == true && activeUrl != backupUrl) {
          await _switchTo(backupUrl, LinkMode.backup);
        }
      }
    } finally {
      probing = false;
      notifyListeners();
    }
  }

  Future<void> _switchTo(String url, LinkMode mode) async {
    api.baseUrl = url;
    activeUrl = url;
    linkMode = mode;
    notifyListeners();
    onActiveUrlChanged?.call();
  }

  /// 请求传输失败后的立即恢复：找到可用线路并切换，返回是否可重试。
  /// 当前线路刚失败，优先探测另一条线，避免白等一次超时。
  Future<bool> _recoverForRetry() async {
    if (!isConnected || backupUrl.isEmpty) return false;
    if (probing) return false;
    probing = true;
    notifyListeners();
    try {
      final onBackup = linkMode == LinkMode.backup;
      final firstUrl = onBackup ? primaryUrl : backupUrl;
      final firstMode = onBackup ? LinkMode.primary : LinkMode.backup;
      final firstUp = await api.probe(
        firstUrl,
        timeout: firstMode == LinkMode.primary ? primaryTimeout : backupTimeout,
      );
      lastProbeAt = DateTime.now();
      if (firstUp) {
        if (onBackup) {
          primaryReachable = true;
        } else {
          backupReachable = true;
        }
        await _switchTo(firstUrl, firstMode);
        return true;
      }
      final secondUrl = onBackup ? backupUrl : primaryUrl;
      final secondMode = onBackup ? LinkMode.backup : LinkMode.primary;
      final secondUp = await api.probe(
        secondUrl,
        timeout: secondMode == LinkMode.primary ? primaryTimeout : backupTimeout,
      );
      lastProbeAt = DateTime.now();
      if (onBackup) {
        primaryReachable = false;
        backupReachable = secondUp;
      } else {
        backupReachable = false;
        primaryReachable = secondUp;
      }
      if (secondUp) {
        await _switchTo(secondUrl, secondMode);
        return true;
      }
      return false;
    } finally {
      probing = false;
      notifyListeners();
    }
  }

  void _syncProbeTimer() {
    if (!isConnected || _disposed) {
      _probeTimer?.cancel();
      _probeTimer = null;
      return;
    }
    _probeTimer ??= Timer.periodic(Duration(seconds: probeIntervalSec), (_) {
      if (!_resumed || !isConnected || probing) return;
      unawaited(checkLinks());
    });
  }

  void _restartProbeTimer() {
    _probeTimer?.cancel();
    _probeTimer = null;
    _syncProbeTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (_resumed && isConnected) {
      unawaited(checkLinks());
    }
  }

  Future<void> logout() async {
    _probeTimer?.cancel();
    _probeTimer = null;
    await storage.clearToken();
    await storage.savePassword(null);
    api.token = '';
    activeUrl = '';
    status = ConnectionStatus.idle;
    error = null;
    primaryReachable = null;
    backupReachable = null;
    lastProbeAt = null;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await storage.saveThemeMode(switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    notifyListeners();
  }

  void handleAuthExpired() {
    if (status == ConnectionStatus.connected) {
      _probeTimer?.cancel();
      _probeTimer = null;
      status = ConnectionStatus.idle;
      error = '登录已失效，请重新登录';
      storage.clearToken();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _probeTimer?.cancel();
    _probeTimer = null;
    _saveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    onActiveUrlChanged = null;
    super.dispose();
  }
}
