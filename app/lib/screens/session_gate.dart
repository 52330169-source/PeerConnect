import 'package:flutter/material.dart';

import '../services/session_controller.dart';
import '../services/app_services.dart';
import 'dashboard/role_home.dart';

/// The home route: what it shows depends only on the session, so a panel can
/// never be reached without one.
class SessionGate extends StatelessWidget {
  const SessionGate({
    super.key,
    required this.session,
    required this.signedOut,
    required this.services,
  });

  final SessionController session;

  /// Builds the welcome screen, with a notice if there is one.
  final Widget Function(String? notice) signedOut;
  final AppServices services;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => switch (session.status) {
      SessionStatus.loading => const _Loading(),
      SessionStatus.signedOut => signedOut(session.message),
      SessionStatus.offline => _Offline(session: session),
      SessionStatus.signedIn => RoleHome(session: session, services: services),
    },
  );
}

/// Wraps login and registration: somebody already logged in (for example by
/// typing the address in the browser) is sent back to their panel.
class GuestOnly extends StatelessWidget {
  const GuestOnly({super.key, required this.session, required this.child});

  final SessionController session;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      if (session.status == SessionStatus.signedOut) return child;
      if (session.status != SessionStatus.loading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            Navigator.popUntil(context, (route) => route.isFirst);
          }
        });
      }
      return const _Loading();
    },
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Offline extends StatelessWidget {
  const _Offline({required this.session});

  final SessionController session;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 16),
            Text(session.message ?? '', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: session.restore,
              child: const Text('Try again'),
            ),
            TextButton(
              onPressed: session.logout,
              child: const Text('Log out on this device'),
            ),
          ],
        ),
      ),
    ),
  );
}
