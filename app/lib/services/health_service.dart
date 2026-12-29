import '../core/network/api_client.dart';

/// What the app knows about the server.
enum ConnectionStatus {
  connected('Connected to server'),
  databaseDown('Server reached, but its database is unavailable'),
  unreachable('Cannot reach the server'),
  badReply('The server sent an unexpected reply'),
  notConfigured('Server address not set in this build');

  const ConnectionStatus(this.label);

  final String label;
}

/// Calls the PHP health endpoint.
class HealthService {
  const HealthService(this.client);

  final ApiClient client;

  Future<ConnectionStatus> check() async {
    try {
      final body = await client.getJson('health.php');
      return body['status'] == 'ok' && body['database'] == 'connected'
          ? ConnectionStatus.connected
          : ConnectionStatus.badReply;
    } on ApiException catch (e) {
      return switch (e.error) {
        ApiError.notConfigured => ConnectionStatus.notConfigured,
        ApiError.network || ApiError.timeout => ConnectionStatus.unreachable,
        // health.php answers 503 when it cannot reach the database.
        ApiError.server when e.statusCode == 503 =>
          ConnectionStatus.databaseDown,
        ApiError.server ||
        ApiError.invalidResponse => ConnectionStatus.badReply,
      };
    }
  }
}
