import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/services/auth_service.dart';
import 'package:peerconnect/services/phone_alerts.dart';
import 'package:peerconnect/services/reminder_service.dart';
import 'package:peerconnect/services/session_controller.dart';
import 'package:peerconnect/services/session_store.dart';

/// Records what would have been scheduled on the phone.
class _Recorder implements PhoneAlerts {
  final calls = <List<PhoneAlert>>[];

  @override
  bool get supported => true;

  @override
  Future<void> replaceAll(List<PhoneAlert> alerts) async => calls.add(alerts);
}

Map<String, Object?> _session(int id, String role, Duration ahead) => {
  'slot_id': id,
  'role': role,
  'subject': 'Databases',
  'room': 'Room A',
  'start_at': DateTime.now().add(ahead).toUtc().toIso8601String(),
};

void main() {
  test('alerts are one hour early and cleared at logout', () async {
    final api = ApiClient(
      config: const ApiConfig('https://example.test/api/'),
      httpClient: MockClient((request) async {
        final file = request.url.pathSegments.last;
        return http.Response(
          jsonEncode(switch (file) {
            'me.php' => {
              'expires_in': 3600,
              'user': {
                'full_name': 'Sara',
                'email': 'sara@example.test',
                'panels': ['student'],
              },
            },
            'upcoming.php' => {
              'sessions': [
                _session(1, 'student', const Duration(minutes: 30)),
                _session(2, 'tutor', const Duration(hours: 5)),
              ],
            },
            _ => {'status': 'ok'},
          }),
          200,
        );
      }),
    );
    final controller = SessionController(
      auth: AuthService(api),
      store: MemorySessionStore(
        StoredSession(
          token: 't',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      ),
    );
    final alerts = _Recorder();
    final reminders = ReminderService(api, controller, alerts);

    await controller.restore();
    await reminders.sync();
    // The session within the hour is too late for an alert.
    final scheduled = alerts.calls.single.single;
    expect(scheduled.id, 2);
    expect(scheduled.title, 'You tutor in 1 hour');
    expect(
      scheduled.at.difference(DateTime.now()).inMinutes,
      inInclusiveRange(238, 240),
    );

    await controller.logout();
    await reminders.sync();
    expect(alerts.calls.last, isEmpty);
    controller.dispose();
  });
}
