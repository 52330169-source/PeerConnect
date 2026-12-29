import '../core/network/api_client.dart';
import 'session_controller.dart';

/// Shared by the panel services: authenticated requests and reply reading.
/// The server decides what is allowed.
abstract class ApiService {
  ApiService(this.api, this.session);

  final ApiClient api;
  final SessionController session;

  Future<Map<String, dynamic>> get(String path) =>
      session.authorized((token) => api.getJson(path, token: token));

  Future<void> post(String path, Map<String, Object?> body) =>
      session.authorized((token) async {
        await api.postJson(path, body, token: token);
      });

  /// The format the API expects, such as 2027-03-05T09:15:00Z.
  static String utcText(DateTime time) {
    final t = time.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)}'
        'T${two(t.hour)}:${two(t.minute)}:00Z';
  }

  /// Joins the filters that have a value into "path?a=1&b=2".
  static String withQuery(String path, Map<String, Object?> values) {
    final query = [
      for (final entry in values.entries)
        if (entry.value != null) '${entry.key}=${entry.value}',
    ].join('&');
    return query.isEmpty ? path : '$path?$query';
  }

  static List<T> list<T>(
    Object? items,
    T Function(Map<String, dynamic>) read,
  ) => [for (final item in items as List) read(item as Map<String, dynamic>)];

  /// A reply with missing or wrong fields becomes an ordinary API error.
  static T read<T>(T Function() build) {
    try {
      return build();
    } on TypeError {
      throw const ApiException(
        ApiError.invalidResponse,
        'The server sent an unexpected reply.',
      );
    }
  }
}
