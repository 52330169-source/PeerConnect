import 'dart:convert';
import 'dart:typed_data';

import '../core/network/api_client.dart';
import '../models/app_user.dart';

/// A picture challenge from the server. Only the server knows the answer.
class CaptchaChallenge {
  const CaptchaChallenge({required this.id, required this.image});

  final String id;
  final Uint8List image;
}

/// A sign-up waiting for the emailed code. No account exists yet.
class PendingRegistration {
  const PendingRegistration({
    required this.email,
    required this.token,
    required this.resendIn,
  });

  final String email;

  /// Proves to the server that this app started the sign-up.
  final String token;

  /// Seconds to wait before another code can be requested.
  final int resendIn;
}

/// The reply to a successful login.
class LoginResult {
  const LoginResult({
    required this.token,
    required this.expiresIn,
    required this.user,
  });

  final String token;
  final Duration expiresIn;
  final AppUser user;
}

/// The reply to "who am I?".
class Profile {
  const Profile({required this.user, required this.expiresIn});

  final AppUser user;
  final Duration expiresIn;
}

/// One number shown on a panel.
class SummaryItem {
  const SummaryItem(this.label, this.value);

  final String label;
  final int value;
}

/// Account requests to the PHP API. Every check is made by the server.
class AuthService {
  AuthService(this._api);

  final ApiClient _api;

  /// Sending an email can take longer than an ordinary request.
  static const _emailWait = Duration(seconds: 30);

  Future<CaptchaChallenge> fetchCaptcha() async {
    final reply = await _api.getJson('auth/captcha.php');
    final id = reply['captcha_id'];
    final image = reply['image'];
    if (id is! String || image is! String) throw _badReply;
    try {
      return CaptchaChallenge(id: id, image: base64Decode(image));
    } on FormatException {
      throw _badReply;
    }
  }

  Future<PendingRegistration> register({
    required String fullName,
    required String email,
    required String password,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final reply = await _api.postJson('auth/register.php', {
      'full_name': fullName.trim(),
      'email': email.trim(),
      'password': password,
      'captcha_id': captchaId,
      'captcha_answer': captchaAnswer.trim(),
    }, wait: _emailWait);

    final token = reply['registration_token'];
    final sentTo = reply['email'];
    final resendIn = reply['resend_in'];
    if (token is! String || sentTo is! String) throw _badReply;
    return PendingRegistration(
      email: sentTo,
      token: token,
      resendIn: resendIn is int ? resendIn : 60,
    );
  }

  /// Returns the seconds to wait before the next resend.
  Future<int> resendCode(PendingRegistration pending) async {
    final reply = await _api.postJson('auth/resend.php', {
      'email': pending.email,
      'registration_token': pending.token,
    }, wait: _emailWait);
    final resendIn = reply['resend_in'];
    return resendIn is int ? resendIn : 60;
  }

  /// The account is created by the server only if the code is right.
  Future<void> verify(PendingRegistration pending, String code) async {
    await _api.postJson('auth/verify.php', {
      'email': pending.email,
      'registration_token': pending.token,
      'code': code.trim(),
    });
  }

  Future<LoginResult> login({
    required String email,
    required String password,
    required String captchaId,
    required String captchaAnswer,
  }) async {
    final reply = await _api.postJson('auth/login.php', {
      'email': email.trim(),
      'password': password,
      'captcha_id': captchaId,
      'captcha_answer': captchaAnswer.trim(),
    });
    final token = reply['token'];
    final expiresIn = reply['expires_in'];
    final user = AppUser.fromJson(reply['user']);
    if (token is! String || expiresIn is! int || user == null) throw _badReply;
    return LoginResult(
      token: token,
      expiresIn: Duration(seconds: expiresIn),
      user: user,
    );
  }

  Future<Profile> profile(String token) async {
    final reply = await _api.getJson('auth/me.php', token: token);
    final expiresIn = reply['expires_in'];
    final user = AppUser.fromJson(reply['user']);
    if (expiresIn is! int || user == null) throw _badReply;
    return Profile(
      user: user,
      expiresIn: Duration(seconds: expiresIn),
    );
  }

  Future<void> logout(String token) async {
    await _api.postJson('auth/logout.php', {}, token: token);
  }

  /// The server answers only if this user may open [panel].
  Future<List<SummaryItem>> summary(String token, Panel panel) async {
    final reply = await _api.getJson(
      '${panel.name}/dashboard.php',
      token: token,
    );
    final items = reply['summary'];
    if (items is! List) throw _badReply;
    return [
      for (final item in items)
        if (item case {'label': final String label, 'value': final int value})
          SummaryItem(label, value),
    ];
  }

  static const _badReply = ApiException(
    ApiError.invalidResponse,
    'The server sent an unexpected reply.',
  );
}
