import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

/// Why a request failed, so screens can react without reading messages.
enum ApiError { notConfigured, network, timeout, server, invalidResponse }

/// The only error [ApiClient] throws. [message] is safe to show to users.
class ApiException implements Exception {
  const ApiException(this.error, this.message, {this.statusCode, this.code});

  final ApiError error;
  final String message;
  final int? statusCode;

  /// The API's short name for the problem, such as `captcha_failed`.
  final String? code;

  @override
  String toString() => 'ApiException(${error.name}, $statusCode): $message';
}

/// Talks to the PHP API. Every request goes through here.
class ApiClient {
  ApiClient({
    this.config = ApiConfig.fromBuild,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 10),
  }) : _http = httpClient ?? http.Client();

  final ApiConfig config;
  final Duration timeout;
  final http.Client _http;

  /// GETs [path] and returns the JSON object in the reply.
  /// [token] is the session token, sent as an Authorization header.
  Future<Map<String, dynamic>> getJson(String path, {String? token}) => _send(
    () => _http.get(
      config.endpoint(path),
      headers: {'Accept': 'application/json', ..._authorization(token)},
    ),
  );

  /// POSTs [body] as JSON to [path] and returns the JSON object in the reply.
  /// [wait] is longer for requests that make the server send an email.
  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, Object?> body, {
    Duration? wait,
    String? token,
  }) => _send(
    () => _http.post(
      config.endpoint(path),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        ..._authorization(token),
      },
      body: jsonEncode(body),
    ),
    wait: wait,
  );

  static Map<String, String> _authorization(String? token) => {
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request, {
    Duration? wait,
  }) async {
    if (!config.isConfigured) {
      throw const ApiException(
        ApiError.notConfigured,
        'The server address is not set up in this build.',
      );
    }

    final http.Response response;
    try {
      response = await request().timeout(wait ?? timeout);
    } on TimeoutException {
      throw const ApiException(
        ApiError.timeout,
        'The server took too long to answer.',
      );
    } on Exception {
      // No network, refused connection, bad certificate and similar.
      throw const ApiException(
        ApiError.network,
        'Could not reach the server. Check your connection.',
      );
    }

    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response response) {
    final status = response.statusCode;
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      body = null; // For example an HTML error page.
    }

    if (status < 200 || status >= 300) {
      final message = body is Map<String, dynamic> ? body['message'] : null;
      final code = body is Map<String, dynamic> ? body['code'] : null;
      throw ApiException(
        ApiError.server,
        message is String ? message : 'The server reported a problem.',
        statusCode: status,
        code: code is String ? code : null,
      );
    }
    if (body is! Map<String, dynamic>) {
      throw ApiException(
        ApiError.invalidResponse,
        'The server sent an unexpected reply.',
        statusCode: status,
      );
    }
    return body;
  }
}
