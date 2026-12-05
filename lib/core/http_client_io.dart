import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// 移动端/桌面端：强制走 IPv4。
///
/// 部分网络下域名会优先解析到 IPv6，而链路不通会导致请求超时。
/// 这里只查询 A 记录并直连 IPv4；TLS 仍由 HttpClient 用原始域名握手，
/// 因此证书校验与 SNI 不受影响。若系统配置了代理，则连接代理本身。
http.Client createHttpClient() {
  final inner = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);

  inner.connectionFactory = (uri, proxyHost, proxyPort) async {
    final targetHost = (proxyHost != null && proxyHost.isNotEmpty)
        ? proxyHost
        : uri.host;
    final targetPort = (proxyHost != null && proxyHost.isNotEmpty)
        ? (proxyPort ?? 80)
        : uri.port;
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
        final socket = await Socket.connect(
          address,
          targetPort,
          timeout: const Duration(seconds: 8),
        );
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
