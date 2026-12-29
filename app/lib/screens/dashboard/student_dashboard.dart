import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/app_user.dart';
import '../../services/app_services.dart';
import '../../services/session_controller.dart';
import '../student/my_reservations.dart';
import '../tutor/tutor_profile_screen.dart';
import 'dashboard_scaffold.dart';

class StudentDashboard extends StatelessWidget {
  const StudentDashboard({
    super.key,
    required this.session,
    required this.services,
    this.switcher,
  });

  final SessionController session;
  final AppServices services;
  final Widget? switcher;

  Future<void> _becomeTutor(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TutorProfileScreen(tutor: services.tutor),
      ),
    );
    if (saved != true) return;
    var message = 'You are now a peer tutor.';
    try {
      // The new role comes from the server; the tutor panel then opens.
      await session.refreshUser();
    } on ApiException {
      message = 'Saved. Reload the app to see your tutor panel.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isTutor = session.user?.panels.contains(Panel.tutor) ?? false;
    return DashboardScaffold(
      session: session,
      panel: Panel.student,
      switcher: switcher,
      content: (reload) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MyReservationsSection(
            student: services.student,
            onChanged: () {
              reload();
              services.reminders.sync();
            },
          ),
          if (!isTutor) ...[
            const SizedBox(height: AppSpacing.md),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Good at a subject? Help other students.'),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () => _becomeTutor(context),
                      icon: const Icon(Icons.school_outlined),
                      label: const Text('Become a peer tutor'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
