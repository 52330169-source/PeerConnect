import 'package:flutter_test/flutter_test.dart';
import 'package:peerconnect/core/config/api_config.dart';

void main() {
  test('local HTTP is accepted only when allowed', () {
    for (final url in [
      'http://10.0.2.2/peerconnect/',
      'http://127.0.0.1/peerconnect/',
      'http://192.168.1.20/peerconnect/',
    ]) {
      expect(ApiConfig(url, allowLocalHttp: true).isConfigured, isTrue);
      expect(ApiConfig(url).isConfigured, isFalse, reason: url);
    }
  });

  test('public hosts never use plain HTTP', () {
    for (final url in [
      'http://example.com/',
      'http://8.8.8.8/',
      'http://172.32.0.1/',
      'http://10.0.2.2.example.com/',
    ]) {
      expect(
        ApiConfig(url, allowLocalHttp: true).isConfigured,
        isFalse,
        reason: url,
      );
    }
  });
}
