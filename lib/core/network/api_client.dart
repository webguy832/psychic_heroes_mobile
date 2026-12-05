import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_endpoints.dart';
import '../utils/storage_service.dart';
import 'api_exception.dart';

class ApiClient {
  /// Callback triggered whenever an unauthorized 401 or expired session occurs
  static void Function()? onUnauthorized;

  static Future<Map<String, String>> _getHeaders({bool requiresAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (requiresAuth) {
      final token = await StorageService.getToken();
      if (token == null || token.isEmpty) {
        onUnauthorized?.call();
        throw ApiUnauthorizedException("Authentication required or session has expired.");
      }
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    final base = (ApiEndpoints.baseUrl.isNotEmpty ? ApiEndpoints.baseUrl : "https://psychicheroes.online/").endsWith('/')
        ? (ApiEndpoints.baseUrl.isNotEmpty ? ApiEndpoints.baseUrl : "https://psychicheroes.online/")
        : '${ApiEndpoints.baseUrl}/';
    final fullPath = '$base$cleanPath';
    final parsed = Uri.parse(fullPath);
    if (queryParameters != null && queryParameters.isNotEmpty) {
      final merged = Map<String, String>.from(parsed.queryParameters)..addAll(queryParameters);
      return parsed.replace(queryParameters: merged);
    }
    return parsed;
  }

  static Future<dynamic> get(String endpoint, {bool requiresAuth = true, bool logoutOn401 = true, Map<String, String>? queryParams}) async {
    try {
      final uri = _buildUri(endpoint, queryParams);
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      final response = await http.get(uri, headers: headers);
      return await _processResponse(response, requiresAuth: requiresAuth, logoutOn401: logoutOn401);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException("Network connection error: ${e.toString()}");
    }
  }

  static Future<dynamic> post(String endpoint, {dynamic body, bool requiresAuth = true, bool logoutOn401 = true, Map<String, String>? queryParams}) async {
    try {
      final uri = _buildUri(endpoint, queryParams);
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      final response = await http.post(
        uri,
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      );
      return await _processResponse(response, requiresAuth: requiresAuth, logoutOn401: logoutOn401);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException("Network connection error: ${e.toString()}");
    }
  }

  static Future<dynamic> put(String endpoint, {dynamic body, bool requiresAuth = true, bool logoutOn401 = true}) async {
    try {
      final uri = _buildUri(endpoint);
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      final response = await http.put(
        uri,
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      );
      return await _processResponse(response, requiresAuth: requiresAuth, logoutOn401: logoutOn401);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException("Network connection error: ${e.toString()}");
    }
  }

  static Future<dynamic> delete(String endpoint, {bool requiresAuth = true, bool logoutOn401 = true}) async {
    try {
      final uri = _buildUri(endpoint);
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      final response = await http.delete(uri, headers: headers);
      return await _processResponse(response, requiresAuth: requiresAuth, logoutOn401: logoutOn401);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException("Network connection error: ${e.toString()}");
    }
  }

  static Future<dynamic> uploadMultipart(
    String endpoint, {
    required List<int> fileBytes,
    required String fileName,
    String fileField = 'file',
    Map<String, String>? fields,
    bool requiresAuth = true,
  }) async {
    try {
      final uri = _buildUri(endpoint);
      final request = http.MultipartRequest('POST', uri);
      if (requiresAuth) {
        final token = await StorageService.getToken();
        if (token == null || token.isEmpty) {
          onUnauthorized?.call();
          throw ApiUnauthorizedException("Authentication required or session has expired.");
        }
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.headers['Accept'] = 'application/json';
      if (fields != null) {
        request.fields.addAll(fields);
      }
      request.files.add(http.MultipartFile.fromBytes(
        fileField,
        fileBytes,
        filename: fileName,
      ));
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return await _processResponse(response, requiresAuth: requiresAuth);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException("Upload error: ${e.toString()}");
    }
  }

  static Future<dynamic> _processResponse(
    http.Response response, {
    bool requiresAuth = true,
    bool logoutOn401 = true,
  }) async {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      try {
        return jsonDecode(response.body);
      } catch (e) {
        throw ApiException("Failed to parse server response: ${e.toString()}", statusCode: response.statusCode);
      }
    } else if (response.statusCode == 401) {
      if (requiresAuth && logoutOn401) {
        // Auto-clear session and notify app only for authenticated requests
        await StorageService.clearSession();
        onUnauthorized?.call();
      }

      String errorMessage = "Your session has expired. Please sign in again.";
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded.containsKey('message') && decoded['message'] != null) {
          errorMessage = decoded['message'].toString();
        } else if (decoded is Map && decoded.containsKey('error') && decoded['error'] != null) {
          errorMessage = decoded['error'].toString();
        } else if (decoded is Map && decoded.containsKey('title') && decoded['title'] != null) {
          errorMessage = decoded['title'].toString();
        }
      } catch (_) {}
      throw ApiUnauthorizedException(errorMessage, 401);
    } else {
      String errorMessage = "Request failed with status code ${response.statusCode}";
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded.containsKey('errors') && decoded['errors'] is Map) {
          final errs = decoded['errors'] as Map;
          final details = errs.entries.map((e) => '${e.key}: ${e.value}').join('; ');
          if (details.isNotEmpty) {
            errorMessage = details;
          }
        } else if (decoded is Map && decoded.containsKey('message') && decoded['message'] != null) {
          errorMessage = decoded['message'].toString();
        } else if (decoded is Map && decoded.containsKey('error') && decoded['error'] != null) {
          errorMessage = decoded['error'].toString();
        } else if (decoded is Map && decoded.containsKey('title') && decoded['title'] != null) {
          errorMessage = decoded['title'].toString();
          if (response.body.isNotEmpty && response.body.length < 300) {
            errorMessage = '$errorMessage (${response.body})';
          }
        }
      } catch (_) {}
      throw ApiException(errorMessage, statusCode: response.statusCode);
    }
  }
}
