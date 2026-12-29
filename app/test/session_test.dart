import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/main.dart';
import 'package:peerconnect/services/session_store.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==';

http.Response _json(int status, Map<String, Object?> body) =>
    http.Response(jsonEncode(body), status);

Map<String, Object?> _user(List<String> panels) => {
  'full_name': 'Sara Haddad',
  'email': 'sara@example.test',
  'panels': panels,
};

/// A fake server, only to test how the app reacts to its replies.
ApiClient _api(
  List<http.Request> sent, {
  List<String> panels = const ['student'],
  int meStatus = 200,
  int summaryStatus = 200,
  bool down = false,
  int expiresIn = 86400,
}) => ApiClient(
  config: const ApiConfig('https://example.test/api/'),
  httpClient: MockClient((request) async {
    sent.add(request);
    if (down) throw http.ClientException('no network');
    return switch (request.url.pathSegments.last) {
      'captcha.php' => _json(200, {'captcha_id': 'c1', 'image': _png}),
      'login.php' => _json(200, {
        'token': 'token-new',
        'expires_in': expiresIn,
        'user': _user(panels),
      }),
      'me.php' => _json(meStatus, {
        'expires_in': expiresIn,
        'user': _user(panels),
      }),
      'logout.php' => _json(200, {'status': 'ok'}),
      'dashboard.php' => _json(summaryStatus, {
        'summary': [
          {'label': 'Upcoming reservations', 'value': 2},
        ],
      }),
      _ => _json(200, {'status': 'ok', 'database': 'connected'}),
    };
  }),
);

StoredSession _stored([Duration left = const Duration(hours: 5)]) =>
    StoredSession(token: 'token-old', expiresAt: DateTime.now().add(left));

Future<void> _open(
  WidgetTester tester,
  ApiClient api,
  SessionStore store,
) async {
  await tester.pumpWidget(PeerConnectApp(apiClient: api, sessionStore: store));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('login stores the token and opens the student panel', (
    tester,
  ) async {
    final sent = <http.Request>[];
    final store = MemorySessionStore();
    await _open(tester, _api(sent), store);
    await _tap(tester, find.text('Log in'));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'sara@example.test');
    await tester.enterText(fields.at(1), 'abcd1234');
    await tester.enterText(fields.at(2), 'k7mq4');
    await _tap(tester, find.widgetWithText(FilledButton, 'Log in'));

    expect(find.text('Student panel'), findsOneWidget);
    expect(find.text('Upcoming reservations'), findsOneWidget);
    expect(store.session?.token, 'token-new');
    final dashboard = sent.lastWhere(
      (r) => r.url.path.endsWith('student/dashboard.php'),
    );
    expect(dashboard.headers['Authorization'], 'Bearer token-new');
  });

  for (final (panels, title) in [
    (['student'], 'Student panel'),
    (['tutor', 'student'], 'Peer Tutor panel'),
    (['admin'], 'Admin panel'),
  ]) {
    testWidgets('a stored session is restored into the $title', (tester) async {
      await _open(
        tester,
        _api([], panels: panels),
        MemorySessionStore(_stored()),
      );
      expect(find.text(title), findsOneWidget);
      // Only tutors have a second panel to switch to.
      expect(
        find.text('Student'),
        panels.length > 1 ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('logout calls the server and forgets the token', (tester) async {
    final sent = <http.Request>[];
    final store = MemorySessionStore(_stored());
    await _open(tester, _api(sent), store);
    await _tap(tester, find.byTooltip('Log out'));

    final logout = sent.singleWhere((r) => r.url.path.endsWith('logout.php'));
    expect(logout.headers['Authorization'], 'Bearer token-old');
    expect(store.session, isNull);
    expect(find.text('Create account'), findsOneWidget);
  });

  testWidgets('a session the server refuses is removed', (tester) async {
    final store = MemorySessionStore(_stored());
    await _open(tester, _api([], meStatus: 401), store);

    expect(store.session, isNull);
    expect(find.textContaining('session has ended'), findsOneWidget);
  });

  testWidgets('a 401 on a panel also logs out', (tester) async {
    final store = MemorySessionStore(_stored());
    await _open(tester, _api([], summaryStatus: 401), store);

    expect(store.session, isNull);
    expect(find.textContaining('session has ended'), findsOneWidget);
  });

  testWidgets('a locally expired session is not even sent', (tester) async {
    final sent = <http.Request>[];
    final store = MemorySessionStore(_stored(const Duration(seconds: -1)));
    await _open(tester, _api(sent), store);

    expect(store.session, isNull);
    expect(sent.where((r) => r.url.path.endsWith('me.php')), isEmpty);
  });

  testWidgets('the panel closes when the 24 hours run out', (tester) async {
    final store = MemorySessionStore(_stored());
    await _open(tester, _api([]), store);
    expect(find.text('Student panel'), findsOneWidget);

    await tester.pump(const Duration(hours: 24, seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Student panel'), findsNothing);
    expect(store.session, isNull);
  });

  testWidgets('no network keeps the session and offers a retry', (
    tester,
  ) async {
    final store = MemorySessionStore(_stored());
    await _open(tester, _api([], down: true), store);

    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Student panel'), findsNothing);
    expect(store.session, isNotNull);
  });

  testWidgets('a logged-in user cannot open the login screen', (tester) async {
    await _open(tester, _api([]), MemorySessionStore(_stored()));
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/login');
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsNothing);
    expect(find.text('Student panel'), findsOneWidget);
  });
}
