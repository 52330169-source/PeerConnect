import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/main.dart';
import 'package:peerconnect/services/session_store.dart';

http.Response _json(Map<String, Object?> body) =>
    http.Response(jsonEncode(body), 200);

const _row = <String, Object?>{
  'student': 'Omar Aziz',
  'tutor': 'Lina Karam',
  'subject': 'Databases',
  'room': 'Study Room A',
  'start_at': '2030-03-05T09:00:00Z',
  'end_at': '2030-03-05T10:00:00Z',
  'state': 'upcoming',
};

/// A fake server, only to test how the screens react to its replies.
class _Server {
  final sent = <http.Request>[];

  late final api = ApiClient(
    config: const ApiConfig('https://example.test/api/'),
    httpClient: MockClient((request) async {
      sent.add(request);
      switch (request.url.pathSegments.last) {
        case 'me.php':
          return _json({
            'expires_in': 3600,
            'user': {
              'full_name': 'Ada Admin',
              'email': 'ada@example.test',
              'panels': ['admin'],
            },
          });
        case 'dashboard.php':
          return _json({'summary': []});
        case 'tutors.php':
          return _json({
            'tutors': [
              {
                'name': 'Lina Karam',
                'email': 'lina@example.test',
                'bio': '',
                'subjects': ['Databases'],
                'sessions': [
                  {
                    'subject': 'Databases',
                    'room': 'Study Room A',
                    'start_at': '2030-03-05T09:00:00Z',
                    'end_at': '2030-03-05T10:00:00Z',
                    'booked': 1,
                    'capacity': 3,
                  },
                ],
              },
            ],
          });
        case 'reservations.php':
          final more = request.url.queryParameters['offset'] == null;
          return _json({
            'reservations': [_row],
            'has_more': more,
            'subjects': [
              {'id': 3, 'name': 'Databases'},
            ],
            'rooms': [
              {'id': 1, 'name': 'Study Room A'},
            ],
          });
        default:
          return _json({
            'helpers': [
              {
                'name': 'Lina Karam',
                'sessions_held': 2,
                'students_helped': 7,
                'unique_students': 5,
              },
              {
                'name': 'Omar Aziz',
                'sessions_held': 4,
                'students_helped': 4,
                'unique_students': 2,
              },
            ],
            'subjects': [
              {'name': 'Databases', 'students_helped': 11},
            ],
          });
      }
    }),
  );
}

Future<_Server> _open(WidgetTester tester, {Size? size}) async {
  final server = _Server();
  tester.view.physicalSize = size ?? const Size(800, 2000);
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
  return server;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the directory shows declared sessions', (tester) async {
    await _open(tester);
    await _tap(tester, find.text('Tutor directory'));
    await _tap(tester, find.text('Lina Karam'));

    expect(find.textContaining('1 of 3 booked'), findsOneWidget);
    expect(find.text('lina@example.test'), findsOneWidget);
  });

  testWidgets('history filters are sent and more can be loaded', (
    tester,
  ) async {
    final server = await _open(tester);
    await _tap(tester, find.text('Reservation history'));
    expect(find.textContaining('Student: Omar Aziz'), findsOneWidget);

    await _tap(tester, find.text('Load more'));
    expect(server.sent.last.url.queryParameters['offset'], '1');
    expect(find.textContaining('Student: Omar Aziz'), findsNWidgets(2));

    await _tap(tester, find.text('Past'));
    await _tap(tester, find.text('All rooms'));
    await _tap(tester, find.text('Study Room A').last);
    expect(server.sent.last.url.queryParameters, {
      'view': 'history',
      'room_id': '1',
    });
  });

  testWidgets('the chart shows values and can change measure', (tester) async {
    await _open(tester);
    await _tap(tester, find.text('Top helpers chart'));
    expect(find.text('Top tutors by students helped'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Lina Karam'), lessThan(top('Omar Aziz')));

    await _tap(tester, find.text('Sessions'));
    expect(find.text('Top tutors by sessions held'), findsOneWidget);
    expect(top('Omar Aziz'), lessThan(top('Lina Karam')));
  });

  testWidgets('admin screens fit a small phone with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await _open(tester, size: const Size(320, 568));
    for (final title in [
      'Tutor directory',
      'Reservation history',
      'Top helpers chart',
    ]) {
      await tester.scrollUntilVisible(find.text(title), 200);
      await _tap(tester, find.text(title));
      expect(tester.takeException(), isNull, reason: title);
      await _tap(tester, find.byType(BackButton));
    }
  });
}
