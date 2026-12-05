import 'package:astrbot_console/core/api_client.dart';
import 'package:astrbot_console/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeBaseUrl', () {
    test('adds http scheme and trims trailing slash', () {
      expect(AstrBotApi.normalizeBaseUrl(' 192.168.1.8:6185/ '),
          'http://192.168.1.8:6185');
      expect(AstrBotApi.normalizeBaseUrl('https://a.top//'),
          'https://a.top');
      expect(AstrBotApi.normalizeBaseUrl(''), '');
    });
  });

  group('isIPv6Literal', () {
    test('rejects bracketed and bare IPv6 literals', () {
      expect(AstrBotApi.isIPv6Literal('http://[::1]:6185'), isTrue);
      expect(AstrBotApi.isIPv6Literal('http://[2408:8207::1]:6185'), isTrue);
      expect(AstrBotApi.isIPv6Literal('[2408:8207::1]'), isTrue);
      expect(AstrBotApi.isIPv6Literal('2408:8207::1'), isTrue);
    });

    test('accepts IPv4 literals and domain names', () {
      expect(AstrBotApi.isIPv6Literal('http://192.168.1.8:6185'), isFalse);
      expect(AstrBotApi.isIPv6Literal('192.168.1.8:6185'), isFalse);
      expect(AstrBotApi.isIPv6Literal('https://astrbot.ai77.top'), isFalse);
      expect(AstrBotApi.isIPv6Literal('astrbot.ai77.top'), isFalse);
      expect(AstrBotApi.isIPv6Literal(''), isFalse);
    });
  });

  group('linkScope', () {
    test('detects private IPv4 ranges as LAN', () {
      expect(AppState.linkScope('http://192.168.1.8:6185'), '内网');
      expect(AppState.linkScope('http://10.0.0.2:6185'), '内网');
      expect(AppState.linkScope('http://172.16.5.4:6185'), '内网');
      expect(AppState.linkScope('http://172.31.0.1:6185'), '内网');
      expect(AppState.linkScope('http://127.0.0.1:6185'), '内网');
      expect(AppState.linkScope('http://localhost:6185'), '内网');
    });

    test('detects public hosts as WAN', () {
      expect(AppState.linkScope('https://astrbot.ai77.top'), '外网');
      expect(AppState.linkScope('http://172.32.0.1:6185'), '外网');
      expect(AppState.linkScope('http://8.8.8.8:6185'), '外网');
      expect(AppState.linkScope(''), '');
    });
  });
}
