import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../models/app_user.dart';
import 'auth_service.dart';
import 'session_store.dart';

enum SessionStatus {
  /// Reading the stored session at app start.
  loading,
  signedOut,

  /// A session is stored but the server cannot be asked about it right now.
  offline,
  signedIn,
}

/// The single place that knows whether somebody is logged in.
///
/// The server decides how long a session lasts. The expiry kept here only
/// saves a pointless request and closes the panels on time.
class SessionController extends ChangeNotifier {
  SessionController({required this.auth, required this.store});

  final AuthService auth;
  final SessionStore store;

  SessionStatus _status = SessionStatus.loading;
  AppUser? _user;
  String? _token;
  String? _message;
  Timer? _expiry;

  SessionStatus get status => _status;
  AppUser? get user => _user;

  /// Why the user is signed out or offline, if there is something to say.
  String? get message => _message;

  /// Called at app start: brings back a stored session if it is still valid.
  Future<void> restore() async {
    _set(SessionStatus.loading);
    StoredSession? stored;
    try {
      stored = await store.read();
    } catch (_) {
      // Unreadable storage (for example after a reinstall): start afresh.
      await _forget();
    }
    if (stored == null) return _set(SessionStatus.signedOut);
    if (!stored.expiresAt.isAfter(DateTime.now())) {
      return _end('Your session has ended. Please log in again.');
    }

    try {
      final profile = await auth.profile(stored.token);
      _start(stored.token, profile.user, profile.expiresIn);
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _end('Your session has ended. Please log in again.');
      } else {
        // Keep the session: the server may be back in a moment.
        _set(SessionStatus.offline, e.message);
      }
    }
  }

  /// Throws [ApiException] if the server refuses; the screen shows why.
  Future<void> login({
    required String email,
    required String password,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final result = await auth.login(
      email: email,
      password: password,
      captchaId: captchaId,
      captchaAnswer: captchaAnswer,
    );
    try {
      await store.write(
        StoredSession(
          token: result.token,
          expiresAt: DateTime.now().add(result.expiresIn),
        ),
      );
    } catch (_) {
      // Still logged in now; it just will not survive a restart.
    }
    _start(result.token, result.user, result.expiresIn);
  }

  /// Ends the session on the server and on this device.
  Future<void> logout() async {
    final token = _token;
    String? warning;
    if (token != null) {
      try {
        await auth.logout(token);
      } on ApiException catch (e) {
        if (e.statusCode != 401) {
          warning =
              'Logged out on this device. The server could not be reached, '
              'so the old session ends when it expires.';
        }
      }
    }
    await _end(warning);
  }

  /// Loads a panel's numbers.
  Future<List<SummaryItem>> summary(Panel panel) =>
      authorized((token) => auth.summary(token, panel));

  /// Reads the user again, for example after becoming a tutor.
  Future<void> refreshUser() async {
    final profile = await authorized(auth.profile);
    _user = profile.user;
    notifyListeners();
  }

  /// Runs a request that needs the session token. If the server refuses the
  /// session, the user is logged out.
  Future<T> authorized<T>(Future<T> Function(String token) request) async {
    final token = _token;
    if (token == null) {
      throw const ApiException(ApiError.server, 'Please log in again.');
    }
    try {
      return await request(token);
    } on ApiException catch (e) {
      if (e.statusCode == 401 && token == _token) {
        await _end('Your session has ended. Please log in again.');
      }
      rethrow;
    }
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  void _start(String token, AppUser user, Duration expiresIn) {
    _token = token;
    _user = user;
    _expiry?.cancel();
    _expiry = Timer(
      expiresIn,
      () => _end('Your session has ended. Please log in again.'),
    );
    _set(SessionStatus.signedIn);
  }

  Future<void> _end(String? message) async {
    _expiry?.cancel();
    _token = null;
    _user = null;
    await _forget();
    _set(SessionStatus.signedOut, message);
  }

  Future<void> _forget() async {
    try {
      await store.clear();
    } catch (_) {
      // Nothing more can be done; the server still enforces expiry.
    }
  }

  void _set(SessionStatus status, [String? message]) {
    _status = status;
    _message = message;
    notifyListeners();
  }
}
