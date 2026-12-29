/// Data the admin screens receive from the server. Times are in the device's
/// own time zone.
library;

DateTime _time(Object? text) => DateTime.parse(text as String).toLocal();

class DeclaredSession {
  const DeclaredSession({
    required this.subject,
    required this.room,
    required this.start,
    required this.end,
    required this.booked,
    required this.capacity,
  });

  final String subject;
  final String room;
  final DateTime start;
  final DateTime end;
  final int booked;
  final int capacity;

  factory DeclaredSession.fromJson(Map<String, dynamic> json) =>
      DeclaredSession(
        subject: json['subject'] as String,
        room: json['room'] as String,
        start: _time(json['start_at']),
        end: _time(json['end_at']),
        booked: json['booked'] as int,
        capacity: json['capacity'] as int,
      );
}

class DirectoryTutor {
  const DirectoryTutor({
    required this.name,
    required this.email,
    required this.bio,
    required this.subjects,
    required this.sessions,
  });

  final String name;
  final String email;
  final String bio;
  final List<String> subjects;
  final List<DeclaredSession> sessions;
}

class AdminReservation {
  const AdminReservation({
    required this.student,
    required this.tutor,
    required this.subject,
    required this.room,
    required this.start,
    required this.end,
    required this.state,
  });

  final String student;
  final String tutor;
  final String subject;
  final String room;
  final DateTime start;
  final DateTime end;

  /// "upcoming", "completed" or "cancelled".
  final String state;

  factory AdminReservation.fromJson(Map<String, dynamic> json) =>
      AdminReservation(
        student: json['student'] as String,
        tutor: json['tutor'] as String,
        subject: json['subject'] as String,
        room: json['room'] as String,
        start: _time(json['start_at']),
        end: _time(json['end_at']),
        state: json['state'] as String,
      );
}

/// A subject or room offered in a filter.
class NamedId {
  const NamedId(this.id, this.name);

  final int id;
  final String name;

  factory NamedId.fromJson(Map<String, dynamic> json) =>
      NamedId(json['id'] as int, json['name'] as String);
}

class ReservationPage {
  const ReservationPage({
    required this.reservations,
    required this.hasMore,
    required this.subjects,
    required this.rooms,
  });

  final List<AdminReservation> reservations;
  final bool hasMore;
  final List<NamedId> subjects;
  final List<NamedId> rooms;
}

class Helper {
  const Helper({
    required this.name,
    required this.sessionsHeld,
    required this.studentsHelped,
    required this.uniqueStudents,
  });

  final String name;
  final int sessionsHeld;
  final int studentsHelped;
  final int uniqueStudents;

  factory Helper.fromJson(Map<String, dynamic> json) => Helper(
    name: json['name'] as String,
    sessionsHeld: json['sessions_held'] as int,
    studentsHelped: json['students_helped'] as int,
    uniqueStudents: json['unique_students'] as int,
  );
}

class Analytics {
  const Analytics({required this.helpers, required this.subjects});

  final List<Helper> helpers;

  /// Students helped per subject.
  final List<(String, int)> subjects;
}
