import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/main.dart';
import 'package:peerconnect/services/session_store.dart';

// A 1x1 PNG standing in for the server's CAPTCHA picture.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==';

http.Response _json(int status, Map<String, Object?> body) =>
    http.Response(jsonEncode(body), status);

/// The network is faked here only to test how the screens react.
ApiClient _api(
  List<http.Request> sent, {
  http.Response Function()? register,
  http.Response Function()? verify,
}) {
  var captchas = 0;
  return ApiClient(
    config: const ApiConfig('https://example.test/api/'),
    httpClient: MockClient((request) async {
      sent.add(request);
      return switch (request.url.pathSegments.last) {
        'captcha.php' => _json(200, {
          'captcha_id': 'c${++captchas}',
          'image': _png,
        }),
        'register.php' =>
          register?.call() ??
              _json(200, {
                'registration_token': 'token-1',
                'email': 'sara@example.test',
                'resend_in': 60,
              }),
        'verify.php' => verify?.call() ?? _json(201, {'status': 'ok'}),
        _ => _json(200, {'status': 'ok', 'database': 'connected'}),
      };
    }),
  );
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _fillAndSubmit(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await _tapText(tester, 'Create account');
  const values = [
    'Sara Haddad',
    'sara@example.test',
    'abcd1234',
    'abcd1234',
    'k7mq4',
  ];
  final fields = find.byType(TextFormField);
  for (var i = 0; i < values.length; i++) {
    await tester.enterText(fields.at(i), values[i]);
  }
  await tester.pumpAndSettle();
  await _tapText(tester, 'Create account');
}

void main() {
  testWidgets('sends the form with the CAPTCHA, then verifies the code', (
    tester,
  ) async {
    final sent = <http.Request>[];
    await tester.pumpWidget(
      PeerConnectApp(apiClient: _api(sent), sessionStore: MemorySessionStore()),
    );
    await _fillAndSubmit(tester);

    final register = sent.singleWhere(
      (r) => r.url.path.endsWith('register.php'),
    );
    final body = jsonDecode(register.body) as Map<String, dynamic>;
    expect(body['captcha_id'], 'c1');
    expect(body['captcha_answer'], 'k7mq4');
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('Send a new code in'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, '123456');
    await _tapText(tester, 'Verify email');

    final verify = sent.singleWhere((r) => r.url.path.endsWith('verify.php'));
    expect(jsonDecode(verify.body), {
      'email': 'sara@example.test',
      'registration_token': 'token-1',
      'code': '123456',
    });
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Your account has been created.'), findsOneWidget);
  });

  testWidgets('a refused registration shows why and loads a new CAPTCHA', (
    tester,
  ) async {
    final sent = <http.Request>[];
    await tester.pumpWidget(
      PeerConnectApp(
        sessionStore: MemorySessionStore(),
        apiClient: _api(
          sent,
          register: () => _json(422, {
            'code': 'captcha_failed',
            'message': 'The security code was wrong or has expired.',
          }),
        ),
      ),
    );
    await _fillAndSubmit(tester);

    expect(
      find.text('The security code was wrong or has expired.'),
      findsOneWidget,
    );
    expect(find.text('Check your email'), findsNothing);
    expect(sent.where((r) => r.url.path.endsWith('captcha.php')), hasLength(2));
  });

  testWidgets('a wrong email code keeps the user on the code screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      PeerConnectApp(
        sessionStore: MemorySessionStore(),
        apiClient: _api(
          [],
          verify: () => _json(422, {
            'code': 'wrong_code',
            'message': 'Wrong code. Attempts left: 4.',
          }),
        ),
      ),
    );
    await _fillAndSubmit(tester);
    await tester.enterText(find.byType(TextFormField).last, '000000');
    await _tapText(tester, 'Verify email');

    expect(find.text('Wrong code. Attempts left: 4.'), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);
  });
}
