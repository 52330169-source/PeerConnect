import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../services/app_services.dart';
import '../../services/session_controller.dart';
import '../tutor/tutor_sessions.dart';
import 'dashboard_scaffold.dart';

class TutorDashboard extends StatelessWidget {
  const TutorDashboard({
    super.key,
    required this.session,
    required this.services,
    this.switcher,
  });

  final SessionController session;
  final AppServices services;
  final Widget? switcher;

  @override
  Widget build(BuildContext context) => DashboardScaffold(
    session: session,
    panel: Panel.tutor,
    switcher: switcher,
    content: (reload) => TutorSessions(
      tutor: services.tutor,
      onChanged: () {
        reload();
        services.reminders.sync();
      },
    ),
  );
}
