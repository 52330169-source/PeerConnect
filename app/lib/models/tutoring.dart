/// Data the tutor screens receive from the server.
library;

class Subject {
  const Subject({
    required this.id,
    required this.code,
    required this.name,
    this.selected = false,
  });

  final int id;
  final String code;
  final String name;

  /// Whether this tutor teaches it.
  final bool selected;

  factory Subject.fromJson(Map<String, dynamic> json) => Subject(
    id: json['id'] as int,
    code: json['code'] as String,
    name: json['name'] as String,
    selected: json['selected'] == true,
  );
}

class Room {
  const Room({
    required this.id,
    required this.name,
    required this.location,
    required this.capacity,
    required this.free,
  });

  final int id;
  final String name;
  final String location;
  final int capacity;

  /// Whether it is free at the time that was asked about.
  final bool free;

  factory Room.fromJson(Map<String, dynamic> json) => Room(
    id: json['id'] as int,
    name: json['name'] as String,
    location: json['location'] as String,
    capacity: json['capacity'] as int,
    free: json['free'] == true,
  );
}

class TutorProfile {
  const TutorProfile({
    required this.isTutor,
    required this.bio,
    required this.subjects,
  });

  final bool isTutor;
  final String bio;
  final List<Subject> subjects;
}

class SlotOptions {
  const SlotOptions({required this.subjects, required this.rooms});

  final List<Subject> subjects;
  final List<Room> rooms;
}

/// One of the tutor's sessions. Times are in the phone's own time zone.
class TutorSlot {
  const TutorSlot({
    required this.id,
    required this.subjectId,
    required this.subject,
    required this.roomId,
    required this.room,
    required this.start,
    required this.end,
    required this.capacity,
    required this.booked,
    required this.students,
    required this.past,
    required this.editable,
  });

  final int id;
  final int subjectId;
  final String subject;
  final int roomId;
  final String room;
  final DateTime start;
  final DateTime end;
  final int capacity;
  final int booked;
  final List<String> students;
  final bool past;

  /// False once it has started or somebody has booked it.
  final bool editable;

  factory TutorSlot.fromJson(Map<String, dynamic> json) => TutorSlot(
    id: json['id'] as int,
    subjectId: json['subject_id'] as int,
    subject: json['subject'] as String,
    roomId: json['room_id'] as int,
    room: json['room'] as String,
    start: DateTime.parse(json['start_at'] as String).toLocal(),
    end: DateTime.parse(json['end_at'] as String).toLocal(),
    capacity: json['capacity'] as int,
    booked: json['booked'] as int,
    students: (json['students'] as List).cast<String>(),
    past: json['past'] == true,
    editable: json['editable'] == true,
  );
}
