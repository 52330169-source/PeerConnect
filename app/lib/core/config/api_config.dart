import 'package:flutter/foundation.dart';

/// The one place the app learns where the PHP API lives.
///
/// The address is fixed when the app is built, so users never type it:
///
///     flutter run --dart-define-from-file=config/api.emulator.example.json
///
/// Release builds accept HTTPS only. Debug builds also accept plain HTTP, but
/// only to this computer or the home network, for testing with XAMPP.
class ApiConfig {
  const ApiConfig(this.rawBaseUrl, {this.allowLocalHttp = false});

  /// The value supplied at build time.
  static const ApiConfig fromBuild = ApiConfig(
    String.fromEnvironment('API_BASE_URL'),
    allowLocalHttp: !kReleaseMode,
  );

  final String rawBaseUrl;
  final bool allowLocalHttp;

  /// The base URL ending in "/", or null if it is missing or not allowed.
  Uri? get baseUrl {
    final uri = Uri.tryParse(rawBaseUrl.trim());
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.hasQuery || uri.hasFragment || uri.userInfo.isNotEmpty) return null;

    final secure = uri.scheme == 'https';
    final localTest =
        allowLocalHttp && uri.scheme == 'http' && _isLocalHost(uri.host);
    if (!secure && !localTest) return null;

    return uri.path.endsWith('/') ? uri : uri.replace(path: '${uri.path}/');
  }

  bool get isConfigured => baseUrl != null;

  /// Full address of an endpoint, e.g. `endpoint('health.php')`.
  Uri endpoint(String path) {
    final base = baseUrl;
    if (base == null) {
      throw StateError('API_BASE_URL is missing or is not an allowed address.');
    }
    return base.resolve(path.startsWith('/') ? path.substring(1) : path);
  }

  /// This computer, the Android emulator's alias for it (10.0.2.2), or a
  /// private home-network address.
  static bool _isLocalHost(String host) {
    if (host == 'localhost') return true;
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null || p < 0 || p > 255)) {
      return false;
    }
    final a = parts[0]!;
    final b = parts[1]!;
    return a == 10 ||
        a == 127 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
  }
}
