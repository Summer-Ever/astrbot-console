import 'dart:convert';

import 'package:astrbot_console/core/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// 校验 probe 只把真正的 AstrBot 判为可达，避免同域网关（如 Magpie 的 401）
/// 被误认为服务器，导致备用线路“可用”但所有请求失败。
void main() {
  AstrBotApi apiWith(Future<http.Response> Function(http.Request) handler) {
    return AstrBotApi(client: MockClient(handler));
  }

  group('probe', () {
    test('accepts a real AstrBot setup-status payload', () async {
      final api = apiWith((req) async {
        expect(req.url.path, '/api/v1/auth/setup-status');
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'message': null,
            'data': {
              'setup_required': false,
              'skip_default_password_auth': false,
              'password_upgrade_required': false,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      expect(await api.probe('https://astrbot.ai77.top'), isTrue);
    });

    test('rejects a gateway 401 that is not AstrBot', () async {
      final api = apiWith((req) async {
        return http.Response(
          jsonEncode({
            'error': {
              'message': 'no API key was sent: send a magpie gateway key',
              'type': 'authentication_error',
            },
          }),
          401,
          headers: {'content-type': 'application/json'},
        );
      });
      expect(await api.probe('https://magpie.ai77.top'), isFalse);
    });

    test('rejects 200 responses that are not AstrBot shape', () async {
      final api = apiWith((req) async {
        return http.Response(jsonEncode({'hello': 'world'}), 200);
      });
      expect(await api.probe('https://example.com'), isFalse);
    });

    test('rejects empty base url without sending a request', () async {
      var called = false;
      final api = apiWith((req) async {
        called = true;
        return http.Response('{}', 200);
      });
      expect(await api.probe(''), isFalse);
      expect(called, isFalse);
    });
  });

  group('probeDetail', () {
    test('ok for a real AstrBot payload', () async {
      final api = apiWith((req) async => http.Response(
            jsonEncode({
              'status': 'ok',
              'data': {'setup_required': false},
            }),
            200,
          ));
      expect(await api.probeDetail('https://astrbot.ai77.top'),
          ProbeResult.ok);
    });

    test('notAstrBot for a gateway 401 error body', () async {
      final api = apiWith((req) async => http.Response(
            jsonEncode({
              'error': {'message': 'no API key was sent', 'type': 'x'},
            }),
            401,
          ));
      expect(await api.probeDetail('https://magpie.ai77.top'),
          ProbeResult.notAstrBot);
    });

    test('unreachable when the connection fails', () async {
      final api = apiWith((req) async => throw Exception('connection refused'));
      expect(await api.probeDetail('http://192.168.1.8:6185'),
          ProbeResult.unreachable);
    });
  });
}
