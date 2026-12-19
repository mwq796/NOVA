import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'config.dart';

/// Exception thrown when an API call returns an HTTP error or fails over the network.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isNetworkError;

  ApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

/// Lightweight HTTP client using [AppConfig.apiBaseUrl].
///
/// Supports a global [onUnauthorized] callback so any 401 response outside
/// login/register automatically clears the expired session and returns to login.
class ApiClient {
  static void Function()? onUnauthorized;
  static bool _handlingUnauthorized = false;

  static void _handleUnauthorizedIfNeeded(String path, int statusCode) {
    if (statusCode != 401) return;
    if (path.startsWith('/auth/login') || path.startsWith('/auth/register')) {
      return;
    }
    if (_handlingUnauthorized) return;
    _handlingUnauthorized = true;
    try {
      onUnauthorized?.call();
    } finally {
      Future.delayed(const Duration(seconds: 1), () {
        _handlingUnauthorized = false;
      });
    }
  }

  static Future<dynamic> get(String path, {String? token}) {
    return _send('GET', path, token: token);
  }

  static Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) {
    return _send('POST', path, body: body, token: token);
  }

  static Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) {
    return _send('PATCH', path, body: body, token: token);
  }

  static Future<dynamic> delete(String path, {String? token}) {
    return _send('DELETE', path, token: token);
  }

  /// Downloads raw file bytes (e.g. article .doc/.docx/.pdf attachment).
  static Future<List<int>> downloadBytes(String path, {String? token}) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    final headers = <String, String>{
      if (token != null) 'Authorization': 'Bearer $token',
    };

    try {
      final response =
          await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      }
      _handleUnauthorizedIfNeeded(path, response.statusCode);
      final dynamic decoded =
          response.body.isNotEmpty ? jsonDecode(response.body) : null;
      final detail = decoded is Map && decoded['detail'] != null
          ? decoded['detail'].toString()
          : 'Download failed (${response.statusCode})';
      throw ApiException(detail, statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException(
        'Download timed out. Check your connection and retry.',
        isNetworkError: true,
      );
    } on SocketException {
      throw ApiException(
        'Cannot reach server. Check your connection.',
        isNetworkError: true,
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        'Download failed. Please try again.',
        isNetworkError: true,
      );
    }
  }

  /// Upload a single file via multipart/form-data (e.g. article .doc/.docx/.pdf).
  static Future<dynamic> postMultipart(
    String path, {
    required String fieldName,
    required String filename,
    String? filePath,
    List<int>? bytes,
    String? token,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    final request = http.MultipartRequest('POST', uri);
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    try {
      if (bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
        );
      } else if (filePath != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            fieldName,
            filePath,
            filename: filename,
          ),
        );
      } else {
        throw ApiException('No file selected for upload.');
      }

      final streamed =
          await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      final dynamic decoded =
          response.body.isNotEmpty ? jsonDecode(response.body) : null;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      _handleUnauthorizedIfNeeded(path, response.statusCode);
      final detail = decoded is Map && decoded['detail'] != null
          ? decoded['detail'].toString()
          : 'Upload failed (${response.statusCode})';

      throw ApiException(detail, statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException(
        'Upload timed out. Check your connection and try again.',
        isNetworkError: true,
      );
    } on SocketException {
      throw ApiException(
        'Cannot reach server. Check your connection.',
        isNetworkError: true,
      );
    } on HttpException {
      throw ApiException(
        'Network communication error. Please try again.',
        isNetworkError: true,
      );
    } on FormatException {
      throw ApiException('Invalid response from server.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        'Connection failed. Please check your internet and retry.',
        isNetworkError: true,
      );
    }
  }

  static Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    try {
      late http.Response response;
      final encodedBody = body != null ? jsonEncode(body) : null;

      switch (method) {
        case 'GET':
          response = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 10));
        case 'POST':
          response = await http
              .post(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 10));
        case 'PATCH':
          response = await http
              .patch(uri, headers: headers, body: encodedBody)
              .timeout(const Duration(seconds: 10));
        case 'DELETE':
          response = await http
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 10));
        default:
          throw ApiException('Unsupported HTTP method: $method');
      }

      final dynamic decoded =
          response.body.isNotEmpty ? jsonDecode(response.body) : null;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }

      _handleUnauthorizedIfNeeded(path, response.statusCode);
      final detail = decoded is Map && decoded['detail'] != null
          ? decoded['detail'].toString()
          : 'Request failed (${response.statusCode})';

      throw ApiException(detail, statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException(
        'Connection timed out. Check your internet and retry.',
        isNetworkError: true,
      );
    } on SocketException {
      throw ApiException(
        'Cannot reach server. Check your connection.',
        isNetworkError: true,
      );
    } on HttpException {
      throw ApiException(
        'Network communication error. Please try again.',
        isNetworkError: true,
      );
    } on FormatException {
      throw ApiException('Invalid response from server.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        'Connection failed. Please check your internet and retry.',
        isNetworkError: true,
      );
    }
  }
}
