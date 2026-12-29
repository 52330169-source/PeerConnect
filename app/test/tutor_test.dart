import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/main.dart';
import 'package:peerconnect/services/api_service.dart';
import 'package:peerconnect/services/session_store.dart';

http.Response _json(int status, Map<String, Object?> body) =>
    http.Response(jsonEncode(body), status);

/// A fake server, only to test how the screens react to its replies.
class _Server {
  _Server({this.tutor = true, this.saveError, this.slots = const []});

  bool tutor;
  final String? saveError;
  List<Map<String, Object?>> slots;
  final sent = <http.Request>[];

  late final api = ApiClient(
    config: const ApiConfig('https://example.test/api/'),
    httpClient: MockClient((request) async {
      sent.add(request);
      final post = request.method == 'POST';
      switch (request.url.pathSegments.last) {
        case 'me.php':
          return _json(200, {
            'expires_in': 3600,
            'user': {
              'full_name': 'Sara Haddad',
              'email': 'sara@example.test',
              'panels': tutor ? ['tutor', 'student'] : ['student'],
            },
          });
        case 'profile.php' when post:
          tutor = true;
          return _json(200, {'status': 'ok'});
        case 'profile.php':
          return _json(200, {
            'is_tutor': tutor,
            'bio': '',
            'subjects': [
              {'id': 3, 'code': 'CS-DB', 'name': 'Databases'},
            ],
          });
        case 'options.php':
          return _json(200, {
            'subjects': [
              {'id': 3, 'code': 'CS-DB', 'name': 'Databases'},
            ],
            'rooms': [
              {
                'id': 1,
                'name': 'Room A',
                'location': 'Library',
                'capacity': 4,
                'free': true,
              },
            ],
          });
        case 'reservations.php':
          return _json(200, {'upcoming': [], 'history': []});
        case 'slots.php':
          return _json(200, {'slots': slots});
        case 'slot_save.php' when saveError != null:
          return _json(409, {'code': 'room_taken', 'message': saveError});
        case 'slot_remove.php':
          slots = [];
          return _json(200, {'status': 'ok'});
        case 'dashboard.php':
          return _json(200, {'summary': []});
        default:
          return _json(200, {'status': 'ok'});
      }
    }),
  );

  Iterable<http.Request> to(String file) =>
      sent.where((r) => r.url.path.endsWith(file) && r.method == 'POST');
}

Map<String, Object?> _slot({List<String> students = const []}) => {
  'id': 7,
  'subject_id': 3,
  'subject': 'Databases',
  'room_id': 1,
  'room': 'Room A',
  'start_at': '2030-03-05T09:00:00Z',
  'end_at': '2030-03-05T10:00:00Z',
  'capacity': 4,
  'booked': students.length,
  'students': students,
  'past': false,
  'editable': students.isEmpty,
};

Future<void> _open(WidgetTester tester, _Server server) async {
  // Tall enough that the whole panel is built at once.
  tester.view.physicalSize = const Size(800, 2400);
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
  test('times are sent to the server in UTC', () {
    expect(
      ApiService.utcText(DateTime.utc(2027, 3, 5, 9, 15)),
      '2027-03-05T09:15:00Z',
    );
  });

  testWidgets('a student registers and gets the tutor panel', (tester) async {
    final server = _Server(tutor: false);
    await _open(tester, server);
    expect(find.text('Student panel'), findsOneWidget);

    await _tap(tester, find.text('Become a peer tutor'));
    await _tap(tester, find.text('Register as tutor'));
    expect(find.text('Choose at least one subject.'), findsOneWidget);
    expect(server.to('profile.php'), isEmpty);

    await _tap(tester, find.text('Databases'));
    await _tap(tester, find.text('Register as tutor'));

    expect(jsonDecode(server.to('profile.php').single.body), {
      'subject_ids': [3],
      'bio': '',
    });
    expect(find.text('Peer Tutor panel'), findsOneWidget);
    // Both panels are now reachable.
    await _tap(tester, find.text('Student'));
    expect(find.text('Student panel'), findsOneWidget);
    expect(find.text('Become a peer tutor'), findsNothing);
  });

  testWidgets('a booked session lists students and is locked', (tester) async {
    await _open(
      tester,
      _Server(
        slots: [
          _slot(students: const ['Omar Aziz']),
        ],
      ),
    );

    expect(find.text('Students: Omar Aziz'), findsOneWidget);
    expect(find.text('Room A - 1 of 4 booked'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Remove'), findsNothing);
  });

  testWidgets('removing asks first, then calls the server', (tester) async {
    final server = _Server(slots: [_slot()]);
    await _open(tester, server);

    await _tap(tester, find.text('Remove'));
    expect(server.to('slot_remove.php'), isEmpty);
    await _tap(tester, find.widgetWithText(FilledButton, 'Remove'));

    expect(jsonDecode(server.to('slot_remove.php').single.body), {'id': 7});
    expect(find.text('Databases'), findsNothing);
  });

  testWidgets('editing sends the slot and shows the server refusal', (
    tester,
  ) async {
    final server = _Server(
      slots: [_slot()],
      saveError: 'This room is already booked during that time.',
    );
    await _open(tester, server);
    await _tap(tester, find.text('Edit'));
    await _tap(tester, find.text('Save session'));

    final body = jsonDecode(server.to('slot_save.php').single.body) as Map;
    expect(body['id'], 7);
    expect(body['start_at'], '2030-03-05T09:00:00Z');
    expect(body['capacity'], 4);
    expect(
      find.text('This room is already booked during that time.'),
      findsOneWidget,
    );
    expect(find.text('Edit session'), findsOneWidget);
  });

  testWidgets('a new session needs a time before it is sent', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _tap(tester, find.text('New session'));
    await _tap(tester, find.text('Save session'));

    expect(
      find.text('Choose a date, start time and end time.'),
      findsOneWidget,
    );
    expect(server.to('slot_save.php'), isEmpty);
  });

  testWidgets('the form fits a small phone with large text', (tester) async {
    final server = _Server(slots: [_slot()]);
    await _open(tester, server);
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Edit'), 200);
    await _tap(tester, find.text('Edit'));
    expect(tester.takeException(), isNull);
  });
}
