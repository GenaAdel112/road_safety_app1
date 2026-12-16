import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:road_safety_app/config/api_config.dart';
import 'package:road_safety_app/utils/background_executor.dart';

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message, {this.fields});

  final int statusCode;
  final String message;
  final Map<String, dynamic>? fields;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Lightweight cross-platform HTTP JSON client (Android & iOS, zero extra dependencies).
class ApiClient {
  ApiClient({String? baseUrl}) : baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final String baseUrl;
  String? _token;

  String? get token => _token;
  bool get hasToken => _token != null && _token!.isNotEmpty;

  void setToken(String? token) {
    _token = token;
  }

  void clearToken() {
    _token = null;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
  }) =>
      _request('GET', path, query: query);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) =>
      _request('POST', path, body: body);

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) =>
      _request('PATCH', path, body: body);

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
  }) =>
      _request('PUT', path, body: body);

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, String>? query,
  }) =>
      _request('DELETE', path, query: query);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: (query != null && query.isNotEmpty) ? query : null,
    );

    final client = HttpClient()..connectionTimeout = ApiConfig.requestTimeout;
    try {
      final request =
          await client.openUrl(method, uri).timeout(ApiConfig.requestTimeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      if (_token != null && _token!.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
      }

      if (body != null) {
        final encoded = utf8.encode(jsonEncode(body));
        request.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/json; charset=utf-8',
        );
        request.add(encoded);
      }

      final response = await request.close().timeout(ApiConfig.requestTimeout);
      final raw = await response.transform(utf8.decoder).join();
      // Decode larger JSON payloads on a background Dart Isolate so the UI thread stays smooth.
      final map = await BackgroundExecutor.decodeJsonMap(raw);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return map;
      }

      final errorObj = map['error'];
      if (errorObj is Map<String, dynamic>) {
        throw ApiException(
          response.statusCode,
          (errorObj['message'] ?? 'Request failed').toString(),
          fields: errorObj['fields'] is Map<String, dynamic>
              ? errorObj['fields'] as Map<String, dynamic>
              : null,
        );
      }
      throw ApiException(response.statusCode, 'Request failed ($raw)');
    } finally {
      client.close();
    }
  }
}
