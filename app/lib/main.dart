import 'package:flutter/material.dart';

import 'core/network/api_client.dart';
import 'core/routes.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/session_gate.dart';
import 'services/auth_service.dart';
import 'services/health_service.dart';
import 'services/phone_alerts.dart';
import 'services/reminder_service.dart';
import 'services/session_controller.dart';
import 'services/admin_service.dart';
import 'services/app_services.dart';
import 'services/session_store.dart';
import 'services/student_service.dart';
import 'services/tutor_service.dart';

void main() => runApp(PeerConnectApp(alerts: platformAlerts()));

class PeerConnectApp extends StatefulWidget {
  const PeerConnectApp({
    super.key,
    this.apiClient,
    this.sessionStore,
    this.alerts = const NoPhoneAlerts(),
  });

  final PhoneAlerts alerts;

  /// Tests pass a fake network and storage; the app uses the real ones.
  final ApiClient? apiClient;
  final SessionStore? sessionStore;

  @override
  State<PeerConnectApp> createState() => _PeerConnectAppState();
}

class _PeerConnectAppState extends State<PeerConnectApp>
    with WidgetsBindingObserver {
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  late final HealthService _health = HealthService(_api);
  late final AuthService _auth = AuthService(_api);
  late final SessionController _session = SessionController(
    auth: _auth,
    store: widget.sessionStore ?? const SecureSessionStore(),
  );
  late final AppServices _services = AppServices(
    tutor: TutorService(_api, _session),
    student: StudentService(_api, _session),
    admin: AdminService(_api, _session),
    reminders: ReminderService(_api, _session, widget.alerts),
  );
  final _navigator = GlobalKey<NavigatorState>();
  SessionStatus? _previous;

  // When a session ends, close any screen opened on top of the panel.
  void _onSession() {
    final signedIn =
        _previous != SessionStatus.signedIn &&
        _session.status == SessionStatus.signedIn;
    final ended =
        _previous == SessionStatus.signedIn &&
        _session.status == SessionStatus.signedOut;
    _previous = _session.status;
    if (ended) _navigator.currentState?.popUntil((route) => route.isFirst);
    if (signedIn || ended) _services.reminders.sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _services.reminders.sync();
  }

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSession);
    WidgetsBinding.instance.addObserver(this);
    _session.restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'PeerConnect',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routes: {
        Routes.welcome: (_) => SessionGate(
          session: _session,
          services: _services,
          signedOut: (notice) => WelcomeScreen(health: _health, notice: notice),
        ),
        Routes.login: (_) => GuestOnly(
          session: _session,
          child: LoginScreen(auth: _auth, session: _session),
        ),
        Routes.register: (_) => GuestOnly(
          session: _session,
          child: RegisterScreen(auth: _auth),
        ),
      },
    );
  }
}
