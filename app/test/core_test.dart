import 'package:flutter_test/flutter_test.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/validators.dart';

void main() {
  group('ApiConfig', () {
    test('accepts HTTPS and joins endpoint paths', () {
      const config = ApiConfig('https://host.example.com/api/public');
      expect(
        config.endpoint('/health.php').toString(),
        'https://host.example.com/api/public/health.php',
      );
    });

    test('rejects missing, plain HTTP and odd addresses', () {
      for (final url in [
        '',
        'http://host.example.com',
        'host.example.com',
        'https://',
        'https://host.example.com/?a=1',
        'https://user:pw@host.example.com',
      ]) {
        expect(ApiConfig(url).isConfigured, isFalse, reason: url);
      }
      expect(() => const ApiConfig('').endpoint('x'), throwsStateError);
    });
  });

  group('Validators', () {
    test('email', () {
      expect(Validators.email('a.b@uni.edu'), isNull);
      expect(Validators.email('  a@uni.edu  '), isNull);
      expect(Validators.email('a@uni'), isNotNull);
      expect(Validators.email('a b@uni.edu'), isNotNull);
    });

    test('new password', () {
      expect(Validators.newPassword('abcd1234'), isNull);
      expect(Validators.newPassword('short1'), isNotNull);
      expect(Validators.newPassword('onlyletters'), isNotNull);
      expect(Validators.newPassword('a1' * 40), isNotNull);
    });
  });
}
