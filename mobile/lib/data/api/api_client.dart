import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../repositories/repositories.dart';

/// Returns a bearer token for the signed-in user (null when signed out).
typedef TokenProvider = Future<String?> Function();

class ApiPage<T> {
  const ApiPage(this.data, this.meta);
  final T data;
  final Map<String, dynamic> meta;
  bool get hasMore => meta['hasMore'] == true;
}

/// JSON client for the Aangan API. Unwraps `{ success, data, meta }` and
/// turns errors into [AppException] with the server's error code.
class ApiClient {
  ApiClient({required this.baseUrl, required this.tokenProvider, http.Client? client})
      : _http = client ?? http.Client();

  final String baseUrl;
  final TokenProvider tokenProvider;
  final http.Client _http;

  static const _timeout = Duration(seconds: 25);
  static const _slowTimeout = Duration(seconds: 75); // AI, uploads

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) q[k] = '$v';
    });
    return Uri.parse('$baseUrl$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<Map<String, String>> _headers({bool json = true}) async {
    final token = await tokenProvider();
    return {
      if (json) 'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const AppException('timeout', 'The server took too long to respond');
    } on SocketException {
      throw const AppException('network', 'No internet connection');
    } on http.ClientException {
      throw const AppException('network', 'Network error');
    } on FormatException {
      throw const AppException('bad_response', 'Unexpected server response');
    }
  }

  ApiPage<dynamic> _decode(http.Response res) {
    Map<String, dynamic> body;
    try {
      body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw AppException(res.statusCode >= 500 ? 'server_error' : 'bad_response', 'HTTP ${res.statusCode}');
    }
    if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] != false) {
      return ApiPage(body['data'], (body['meta'] as Map?)?.cast<String, dynamic>() ?? const {});
    }
    final err = (body['error'] as Map?)?.cast<String, dynamic>() ?? const {};
    final code = err['code'] as String? ??
        switch (res.statusCode) {
          401 => 'unauthorized',
          403 => 'forbidden',
          404 => 'not_found',
          429 => 'rate_limited',
          _ => 'server_error',
        };
    throw AppException(code, err['message'] as String?);
  }

  Future<ApiPage<dynamic>> _send(String method, String path,
      {Map<String, dynamic>? query, Object? body, bool slow = false}) {
    return _guard(() async {
      final req = http.Request(method, _uri(path, query))..headers.addAll(await _headers());
      if (body != null) req.body = jsonEncode(body);
      final streamed = await _http.send(req).timeout(slow ? _slowTimeout : _timeout);
      final res = await http.Response.fromStream(streamed).timeout(slow ? _slowTimeout : _timeout);
      return _decode(res);
    });
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async =>
      (await _send('GET', path, query: query)).data;
  Future<ApiPage<dynamic>> getPage(String path, {Map<String, dynamic>? query}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body, bool slow = false]) async =>
      (await _send('POST', path, body: body ?? const {}, slow: slow)).data;
  Future<dynamic> patch(String path, Object body) async => (await _send('PATCH', path, body: body)).data;
  Future<dynamic> put(String path, [Object? body]) async => (await _send('PUT', path, body: body ?? const {})).data;
  Future<dynamic> delete(String path, [Object? body]) async => (await _send('DELETE', path, body: body)).data;

  /// Multipart upload of a local file in field "file". Returns `data`.
  Future<dynamic> upload(String path, String filePath, {Map<String, dynamic>? query, String? contentType}) {
    return _guard(() async {
      final req = http.MultipartRequest('POST', _uri(path, query))
        ..headers.addAll(await _headers(json: false))
        ..files.add(await http.MultipartFile.fromPath('file', filePath));
      final streamed = await _http.send(req).timeout(_slowTimeout);
      final res = await http.Response.fromStream(streamed).timeout(_slowTimeout);
      return _decode(res).data;
    });
  }

  /// POST that returns raw bytes (e.g. text-to-speech audio).
  Future<Uint8List> postForBytes(String path, Object body) {
    return _guard(() async {
      final res = await _http
          .post(_uri(path), headers: await _headers(), body: jsonEncode(body))
          .timeout(_slowTimeout);
      if (res.statusCode >= 200 && res.statusCode < 300) return res.bodyBytes;
      _decode(res); // throws AppException
      throw const AppException('server_error');
    });
  }
}
