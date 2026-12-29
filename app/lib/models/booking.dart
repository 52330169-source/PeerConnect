/// Data the student screens receive from the server. Times are in the device's
/// own time zone.
library;

import 'tutoring.dart';

DateTime _time(Object? text) => DateTime.parse(text as String).toLocal();

/// A session a student can look at and book.
class SessionOffer {
  const SessionOffer({
    required this.id,
    required this.subject,
    required this.tutor,
    required this.room,
    required this.location,
    required this.roomCapacity,
    required this.capacity,
    required this.seatsLeft,
    required this.start,
    required this.end,
  });

  final int id;
  final String subject;
  final String tutor;
  final String room;
  final String location;
  final int roomCapacity;
  final int capacity;
  final int seatsLeft;
  final DateTime start;
  final DateTime end;

  factory SessionOffer.fromJson(Map<String, dynamic> json) => SessionOffer(
    id: json['id'] as int,
    subject: json['subject'] as String,
    tutor: json['tutor'] as String,
    room: json['room'] as String,
    location: json['location'] as String,
    roomCapacity: json['room_capacity'] as int,
    capacity: json['capacity'] as int,
    seatsLeft: json['seats_left'] as int,
    start: _time(json['start_at']),
    end: _time(json['end_at']),
  );
}

class SearchResult {
  const SearchResult({required this.subjects, required this.sessions});

  final List<Subject> subjects;
  final List<SessionOffer> sessions;
}

/// Whether this student may book a session, and if not why.
enum BookingState { available, booked, own, started, full, conflict }

class SessionDetails {
  const SessionDetails({
    required this.state,
    required this.session,
    required this.tutorBio,
    required this.tutorSubjects,
  });

  final BookingState state;
  final SessionOffer session;
  final String tutorBio;
  final List<String> tutorSubjects;
}

class Reservation {
  const Reservation({
    required this.slotId,
    required this.subject,
    required this.tutor,
    required this.room,
    required this.start,
    required this.end,
    required this.state,
    required this.canCancel,
  });

  final int slotId;
  final String subject;
  final String tutor;
  final String room;
  final DateTime start;
  final DateTime end;

  /// "upcoming", "completed" or "cancelled".
  final String state;
  final bool canCancel;

  factory Reservation.fromJson(Map<String, dynamic> json) => Reservation(
    slotId: json['slot_id'] as int,
    subject: json['subject'] as String,
    tutor: json['tutor'] as String,
    room: json['room'] as String,
    start: _time(json['start_at']),
    end: _time(json['end_at']),
    state: json['state'] as String,
    canCancel: json['can_cancel'] == true,
  );
}

class MyReservations {
  const MyReservations({required this.upcoming, required this.history});

  final List<Reservation> upcoming;
  final List<Reservation> history;
}
