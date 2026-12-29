import 'package:flutter/material.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../services/health_service.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/connection_status.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.health, this.notice});

  final HealthService health;

  /// For example why the last session ended.
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: LayoutBuilder(
          // Fills tall screens and scrolls on short ones.
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.maxContentWidth,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSpacing.md),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: BrandMark(),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'PeerConnect',
                          style: text.headlineMedium?.copyWith(
                            color: AppColors.white,
                            fontSize: 36,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Study together. Book a peer tutor in the subject '
                          'you need, at a time that suits you.',
                          style: text.bodyLarge?.copyWith(
                            color: AppColors.tealSoft,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        const _Feature(
                          icon: Icons.search,
                          label: 'Find sessions by subject and time',
                        ),
                        const _Feature(
                          icon: Icons.meeting_room_outlined,
                          label: 'See the room and seats left',
                        ),
                        const _Feature(
                          icon: Icons.notifications_active_outlined,
                          label: 'Get a reminder 1 hour before',
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        if (notice != null) ...[
                          Text(
                            notice!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.tealBright),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.tealBright,
                            foregroundColor: AppColors.navyDeep,
                          ),
                          onPressed: () =>
                              Navigator.pushNamed(context, Routes.login),
                          child: const Text('Log in'),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.white,
                            side: const BorderSide(color: AppColors.white),
                          ),
                          onPressed: () =>
                              Navigator.pushNamed(context, Routes.register),
                          child: const Text('Create account'),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ConnectionStatusBar(service: health),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Icon(icon, color: AppColors.tealBright),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(label, style: const TextStyle(color: AppColors.white)),
          ),
        ],
      ),
    );
  }
}
