import 'package:flutter/material.dart';

/// "Tue, Mar 5, 9:00 AM - 10:00 AM" in the device's own format.
String sessionTime(BuildContext context, DateTime start, DateTime end) {
  final format = MaterialLocalizations.of(context);
  String time(DateTime t) => format.formatTimeOfDay(TimeOfDay.fromDateTime(t));
  return '${format.formatMediumDate(start)}, ${time(start)} - ${time(end)}';
}
