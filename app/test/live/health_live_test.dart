import 'package:flutter_test/flutter_test.dart';
import 'package:peerconnect/core/config/api_config.dart';
import 'package:peerconnect/core/network/api_client.dart';
import 'package:peerconnect/services/health_service.dart';

/// Sends a real request. Skipped unless an address is given:
///
///     flutter test test/live --dart-define=API_BASE_URL=http://127.0.0.1/peerconnect/
///
/// Add --dart-define=EXPECT=databaseDown to test an outage.
void main() {
  const expected = String.fromEnvironment('EXPECT', defaultValue: 'connected');

  test('real health endpoint reports $expected', () async {
    final status = await HealthService(ApiClient()).check();
    expect(status.name, expected);
  }, skip: ApiConfig.fromBuild.isConfigured ? false : 'API_BASE_URL not set');
}
