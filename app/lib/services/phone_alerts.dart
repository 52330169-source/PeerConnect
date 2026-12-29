import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// One alert the phone should show an hour before a session.
class PhoneAlert {
  const PhoneAlert({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
}

/// Where scheduled alerts go. Email reminders from the server work without it.
abstract class PhoneAlerts {
  bool get supported;

  /// Drops every scheduled alert and schedules these instead, so cancelled or
  /// moved sessions cannot leave an old alert behind.
  Future<void> replaceAll(List<PhoneAlert> alerts);
}

/// For the web build and tests: no phone notifications.
class NoPhoneAlerts implements PhoneAlerts {
  const NoPhoneAlerts();

  @override
  bool get supported => false;

  @override
  Future<void> replaceAll(List<PhoneAlert> alerts) async {}
}

/// Android notifications that fire even when the app is closed.
class AndroidPhoneAlerts implements PhoneAlerts {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  @override
  bool get supported => true;

  @override
  Future<void> replaceAll(List<PhoneAlert> alerts) async {
    if (!_ready) {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
    }
    await _plugin.cancelAll();
    if (alerts.isEmpty) return;
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    for (final alert in alerts) {
      await _plugin.zonedSchedule(
        id: alert.id,
        title: alert.title,
        body: alert.body,
        scheduledDate: tz.TZDateTime.from(alert.at, tz.UTC),
        // Needs no special "exact alarm" permission; Android may delay it a
        // few minutes to save battery.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'session_reminders',
            'Session reminders',
            channelDescription: 'One hour before a tutoring session',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    }
  }
}

/// The right kind for the device the app is running on.
PhoneAlerts platformAlerts() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? AndroidPhoneAlerts()
    : const NoPhoneAlerts();
