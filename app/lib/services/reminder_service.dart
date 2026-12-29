import 'package:flutter/foundation.dart';

import 'api_service.dart';
import 'phone_alerts.dart';
import 'session_controller.dart';

/// Keeps the phone's scheduled alerts matching the user's sessions.
class ReminderService extends ApiService {
  ReminderService(super.api, super.session, this.alerts);

  final PhoneAlerts alerts;
  Future<void> _last = Future.value();

  /// Call after anything that may change the user's sessions. Runs one at a
  /// time, in the order asked.
  Future<void> sync() => _last = _last.then((_) => _sync());

  Future<void> _sync() async {
    if (!alerts.supported) return;
    try {
      if (session.status == SessionStatus.signedOut) {
        await alerts.replaceAll(const []);
      } else if (session.status == SessionStatus.signedIn) {
        await alerts.replaceAll(await _upcoming());
      }
    } catch (error) {
      // Alerts are an extra: never let them break the screen in use.
      debugPrint('Could not update phone alerts: ${error.runtimeType}');
    }
  }

  Future<List<PhoneAlert>> _upcoming() async {
    final reply = await get('reminders/upcoming.php');
    final now = DateTime.now();
    return [
      for (final item in reply['sessions'] as List)
        if (_alert(item as Map<String, dynamic>) case final alert
            when alert.at.isAfter(now))
          alert,
    ];
  }

  PhoneAlert _alert(Map<String, dynamic> json) {
    final start = DateTime.parse(json['start_at'] as String);
    final tutoring = json['role'] == 'tutor';
    return PhoneAlert(
      id: json['slot_id'] as int,
      at: start.subtract(const Duration(hours: 1)),
      title: tutoring ? 'You tutor in 1 hour' : 'Session in 1 hour',
      body: '${json['subject']} - ${json['room']}',
    );
  }
}
