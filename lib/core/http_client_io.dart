import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// 移动端/桌面端：强制走 IPv4，并在连接工厂内完成 TLS。
///
/// 部分网络下域名会优先解析到 IPv6，而链路不通会导致请求超时。
/// 这里只查询 A 记录并直连 IPv4；证书校验与 SNI 仍按原始域名。
/// 注意：一旦设置了 connectionFactory，Dart 的 HttpClient 不会对返回的
/// Socket 再做 TLS，https 必须在这里用 SecureSocket 自行握手。
http.Client createHttpClient() {
  final inner = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);

  inner.connectionFactory = (uri, proxyHost, proxyPort) async {
    final hasProxy = proxyHost != null && proxyHost.isNotEmpty;
    final targetHost = hasProxy ? proxyHost : uri.host;
    final targetPort = hasProxy ? (proxyPort ?? 80) : uri.port;
    final addresses = await InternetAddress.lookup(
      targetHost,
      type: InternetAddressType.IPv4,
    );
    if (addresses.isEmpty) {
      throw SocketException('该地址没有可用的 IPv4 记录：$targetHost');
    }
    Object? lastError;
    for (final address in addresses) {
      try {
        final task = await Socket.startConnect(address, targetPort);
        Socket socket = await task.socket.timeout(const Duration(seconds: 8));
        if (!hasProxy && uri.scheme == 'https') {
          try {
            socket = await SecureSocket.secure(socket, host: uri.host)
                .timeout(const Duration(seconds: 10));
          } catch (_) {
            socket.destroy();
            rethrow;
          }
        }
        return ConnectionTask.fromSocket(
          Future.value(socket),
          () => socket.destroy(),
        );
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? SocketException('IPv4 连接失败：$targetHost');
  };

  return IOClient(inner);
}
