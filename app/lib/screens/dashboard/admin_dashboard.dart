import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/app_user.dart';
import '../../services/app_services.dart';
import '../../services/session_controller.dart';
import '../admin/analytics_screen.dart';
import '../admin/reservation_history_screen.dart';
import '../admin/tutor_directory_screen.dart';
import 'dashboard_scaffold.dart';

class AdminDashboard extends StatelessWidget {
  const AdminDashboard({
    super.key,
    required this.session,
    required this.services,
  });

  final SessionController session;
  final AppServices services;

  Widget _entry(
    BuildContext context,
    IconData icon,
    String title,
    String detail,
    Widget Function() screen,
  ) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(detail),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => screen()),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => DashboardScaffold(
    session: session,
    panel: Panel.admin,
    content: (_) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _entry(
          context,
          Icons.badge_outlined,
          'Tutor directory',
          'Tutors, subjects and availability',
          () => TutorDirectoryScreen(admin: services.admin),
        ),
        const SizedBox(height: AppSpacing.sm),
        _entry(
          context,
          Icons.receipt_long_outlined,
          'Reservation history',
          'Filter by date, subject and room',
          () => ReservationHistoryScreen(admin: services.admin),
        ),
        const SizedBox(height: AppSpacing.sm),
        _entry(
          context,
          Icons.bar_chart,
          'Top helpers chart',
          'Who has helped the most',
          () => AnalyticsScreen(admin: services.admin),
        ),
      ],
    ),
  );
}
