import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/main.dart';
import 'package:peerconnect/services/session_store.dart';

http.Response _json(int status, Map<String, Object?> body) =>
    http.Response(jsonEncode(body), status);

const _session = <String, Object?>{
  'id': 5,
  'subject_id': 3,
  'subject': 'Databases',
  'tutor': 'Lina Karam',
  'room': 'Study Room A',
  'location': 'Library',
  'room_capacity': 4,
  'capacity': 3,
  'seats_left': 2,
  'start_at': '2030-03-05T09:00:00Z',
  'end_at': '2030-03-05T10:00:00Z',
};

Map<String, Object?> _reservation(String state) => {
  'slot_id': 5,
  'subject': 'Databases',
  'tutor': 'Lina Karam',
  'room': 'Study Room A',
  'start_at': '2030-03-05T09:00:00Z',
  'end_at': '2030-03-05T10:00:00Z',
  'state': state,
  'can_cancel': state == 'upcoming',
};

/// A fake server, only to test how the screens react to its replies.
class _Server {
  _Server({this.reserveError});

  final String? reserveError;
  bool booked = false;
  final sent = <http.Request>[];

  late final api = ApiClient(
    config: const ApiConfig('https://example.test/api/'),
    httpClient: MockClient((request) async {
      sent.add(request);
      switch (request.url.pathSegments.last) {
        case 'me.php':
          return _json(200, {
            'expires_in': 3600,
            'user': {
              'full_name': 'Sara Haddad',
              'email': 'sara@example.test',
              'panels': ['student'],
            },
          });
        case 'dashboard.php':
          return _json(200, {'summary': []});
        case 'reservations.php':
          return _json(200, {
            'upcoming': [if (booked) _reservation('upcoming')],
            'history': [],
          });
        case 'search.php':
          return _json(200, {
            'subjects': [
              {'id': 3, 'code': 'CS-DB', 'name': 'Databases'},
            ],
            'sessions': [if (!booked) _session],
          });
        case 'session.php':
          return _json(200, {
            'state': booked ? 'booked' : 'available',
            'session': _session,
            'tutor': {
              'name': 'Lina Karam',
              'bio': 'Third year',
              'subjects': ['Databases'],
            },
          });
        case 'reserve.php':
          if (reserveError != null) {
            return _json(409, {'code': 'full', 'message': reserveError});
          }
          booked = true;
          return _json(201, {'status': 'ok'});
        case 'cancel.php':
          booked = false;
          return _json(200, {'status': 'ok'});
        default:
          return _json(404, {'code': 'not_found', 'message': 'No'});
      }
    }),
  );

  Iterable<http.Request> to(String file) =>
      sent.where((r) => r.url.path.endsWith(file));
}

Future<void> _open(WidgetTester tester, _Server server) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    PeerConnectApp(
      apiClient: server.api,
      sessionStore: MemorySessionStore(
        StoredSession(
          token: 't',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('search, inspect, reserve and cancel', (tester) async {
    final server = _Server();
    await _open(tester, server);
    expect(find.text('You have no upcoming reservations.'), findsOneWidget);

    await _tap(tester, find.text('Find a session'));
    await _tap(tester, find.textContaining('2 of 3 seats left'));
    expect(find.text('Lina Karam'), findsOneWidget);
    expect(find.textContaining('Room holds 4'), findsOneWidget);

    await _tap(tester, find.text('Reserve my seat'));
    expect(jsonDecode(server.to('reserve.php').single.body), {'slot_id': 5});
    expect(find.text('You have booked this session.'), findsOneWidget);

    await _tap(tester, find.byType(BackButton));
    expect(find.textContaining('No sessions match'), findsOneWidget);
    await _tap(tester, find.byType(BackButton));

    await _tap(tester, find.text('Cancel'));
    expect(server.to('cancel.php'), isEmpty);
    await _tap(tester, find.text('Cancel reservation'));
    expect(jsonDecode(server.to('cancel.php').single.body), {'slot_id': 5});
    expect(find.text('You have no upcoming reservations.'), findsOneWidget);
  });

  testWidgets('a refusal from the server is shown', (tester) async {
    await _open(tester, _Server(reserveError: 'This session is full.'));
    await _tap(tester, find.text('Find a session'));
    await _tap(tester, find.textContaining('seats left'));
    await _tap(tester, find.text('Reserve my seat'));

    expect(find.text('This session is full.'), findsOneWidget);
  });

  testWidgets('a subject choice is sent with the search', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('Find a session'));
    await _tap(tester, find.text('All subjects'));
    await _tap(tester, find.text('Databases').last);

    expect(server.to('search.php').last.url.query, 'subject_id=3');
  });

  testWidgets('search fits a small phone with large text', (tester) async {
    await _open(tester, _Server());
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Find a session'), 200);
    await _tap(tester, find.text('Find a session'));
    expect(tester.takeException(), isNull);
  });
}
