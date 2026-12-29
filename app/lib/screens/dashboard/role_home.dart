import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../services/session_controller.dart';
import '../../services/app_services.dart';
import 'admin_dashboard.dart';
import 'student_dashboard.dart';
import 'tutor_dashboard.dart';

/// Opens the panel that matches the logged-in user's role.
class RoleHome extends StatefulWidget {
  const RoleHome({super.key, required this.session, required this.services});

  final SessionController session;
  final AppServices services;

  @override
  State<RoleHome> createState() => _RoleHomeState();
}

class _RoleHomeState extends State<RoleHome> {
  Panel? _chosen;

  @override
  Widget build(BuildContext context) {
    final panels = widget.session.user!.panels;
    // Until the user chooses, open their first panel (tutor for tutors).
    final panel = panels.contains(_chosen) ? _chosen! : panels.first;
    final switcher = panels.length < 2
        ? null
        : SegmentedButton<Panel>(
            segments: [
              for (final panel in panels)
                ButtonSegment(value: panel, label: Text(panel.title)),
            ],
            selected: {panel},
            onSelectionChanged: (choice) =>
                setState(() => _chosen = choice.first),
          );

    return switch (panel) {
      Panel.student => StudentDashboard(
        key: const ValueKey(Panel.student),
        session: widget.session,
        services: widget.services,
        switcher: switcher,
      ),
      Panel.tutor => TutorDashboard(
        key: const ValueKey(Panel.tutor),
        session: widget.session,
        services: widget.services,
        switcher: switcher,
      ),
      Panel.admin => AdminDashboard(
        session: widget.session,
        services: widget.services,
      ),
    };
  }
}
