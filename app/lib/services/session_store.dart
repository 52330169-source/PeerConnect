import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// What is kept on the device between app starts: never the password.
class StoredSession {
  const StoredSession({required this.token, required this.expiresAt});

  final String token;
  final DateTime expiresAt;
}

abstract class SessionStore {
  Future<StoredSession?> read();
  Future<void> write(StoredSession session);
  Future<void> clear();
}

/// Android: encrypted with a key held by the Android Keystore.
/// Web: encrypted in the browser's local storage, but the key is kept there
/// too, so it protects far less. The web build is for development only.
class SecureSessionStore implements SessionStore {
  const SecureSessionStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;
  static const _key = 'session';

  @override
  Future<StoredSession?> read() async {
    final text = await _storage.read(key: _key);
    if (text == null) return null;
    final data = jsonDecode(text);
    if (data is! Map<String, dynamic>) return null;
    final token = data['token'];
    final expiresAt = DateTime.tryParse('${data['expires_at']}');
    if (token is! String || expiresAt == null) return null;
    return StoredSession(token: token, expiresAt: expiresAt);
  }

  @override
  Future<void> write(StoredSession session) => _storage.write(
    key: _key,
    value: jsonEncode({
      'token': session.token,
      'expires_at': session.expiresAt.toUtc().toIso8601String(),
    }),
  );

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Forgets everything when the app closes. Used by the tests.
class MemorySessionStore implements SessionStore {
  MemorySessionStore([this.session]);

  StoredSession? session;

  @override
  Future<StoredSession?> read() async => session;

  @override
  Future<void> write(StoredSession value) async => session = value;

  @override
  Future<void> clear() async => session = null;
}
