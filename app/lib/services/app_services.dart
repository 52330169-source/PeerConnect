import 'admin_service.dart';
import 'reminder_service.dart';
import 'student_service.dart';
import 'tutor_service.dart';

/// The panel services, passed down together.
class AppServices {
  const AppServices({
    required this.tutor,
    required this.student,
    required this.admin,
    required this.reminders,
  });

  final TutorService tutor;
  final StudentService student;
  final AdminService admin;
  final ReminderService reminders;
}
