import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/main.dart';
import 'package:peerconnect/services/session_store.dart';
import 'package:peerconnect/services/health_service.dart';

const _config = ApiConfig('https://api.test/peerconnect');

ApiClient _client(MockClientHandler handler) => ApiClient(
  config: _config,
  httpClient: MockClient(handler),
  timeout: const Duration(milliseconds: 50),
);

ApiClient _replying(int status, String body) =>
    _client((_) async => http.Response(body, status));

Matcher _fails(ApiError error, [int? status]) => throwsA(
  isA<ApiException>()
      .having((e) => e.error, 'error', error)
      .having((e) => e.statusCode, 'status', status),
);

const _ok = '{"status":"ok","database":"connected"}';

void main() {
  group('ApiClient', () {
    test('requests the configured address and decodes JSON', () async {
      late Uri asked;
      final client = _client((request) async {
        asked = request.url;
        return http.Response(_ok, 200);
      });

      final body = await client.getJson('health.php');

      expect(asked.toString(), 'https://api.test/peerconnect/health.php');
      expect(body['database'], 'connected');
    });

    test('rejects replies that are not a JSON object', () async {
      for (final body in ['<html>oops</html>', '', '[1,2]', '{"status":']) {
        await expectLater(
          _replying(200, body).getJson('health.php'),
          _fails(ApiError.invalidResponse, 200),
        );
      }
    });

    test('reports server errors, with or without JSON', () async {
      await expectLater(
        _replying(500, '<html>Server Error</html>').getJson('x'),
        _fails(ApiError.server, 500),
      );
      await expectLater(
        _replying(405, '{"message":"Method not allowed"}').getJson('x'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Method not allowed',
          ),
        ),
      );
    });

    test('reports network failure and timeout', () async {
      await expectLater(
        _client((_) async => throw http.ClientException('refused'))
            .getJson('x'),
        _fails(ApiError.network),
      );
      await expectLater(
        _client((_) => Completer<http.Response>().future).getJson('x'),
        _fails(ApiError.timeout),
      );
    });

    test('does not send anything when not configured', () async {
      final client = ApiClient(
        config: const ApiConfig(''),
        httpClient: MockClient((_) async => fail('no request expected')),
      );
      await expectLater(
        client.getJson('health.php'),
        _fails(ApiError.notConfigured),
      );
    });
  });

  test('HealthService turns replies into a status', () async {
    Future<ConnectionStatus> status(int code, String body) =>
        HealthService(_replying(code, body)).check();

    expect(await status(200, _ok), ConnectionStatus.connected);
    expect(await status(503, '{}'), ConnectionStatus.databaseDown);
    expect(await status(500, ''), ConnectionStatus.badReply);
    expect(await status(200, '{"status":"no"}'), ConnectionStatus.badReply);
    expect(await status(200, 'not json'), ConnectionStatus.badReply);
  });

  testWidgets('welcome screen shows the status and can retry', (tester) async {
    var up = false;
    final client = _client((_) async {
      if (!up) throw http.ClientException('refused');
      return http.Response(_ok, 200);
    });

    await tester.pumpWidget(
      PeerConnectApp(apiClient: client, sessionStore: MemorySessionStore()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cannot reach the server'), findsOneWidget);

    up = true;
    final retry = find.text('Cannot reach the server');
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('Connected to server'), findsOneWidget);
  });
}
