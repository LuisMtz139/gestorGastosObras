import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../security/session_manager.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Cliente HTTP centralizado con inyección automática del token JWT.
class ApiClient {
  const ApiClient();

  Map<String, String> _headers({bool auth = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth && SessionManager.instance.token != null) {
      headers['Authorization'] = 'Bearer ${SessionManager.instance.token}';
    }
    return headers;
  }

  Future<Map<String, dynamic>> get(String path, {bool auth = true}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final response = await http
        .get(uri, headers: _headers(auth: auth))
        .timeout(const Duration(seconds: 12));
    return _decode(response);
  }

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final response = await http
        .post(uri, headers: _headers(auth: auth), body: jsonEncode(body))
        .timeout(const Duration(seconds: 12));
    return _decode(response);
  }

  Future<Map<String, dynamic>> patch(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final response = await http
        .patch(uri, headers: _headers(auth: auth), body: jsonEncode(body))
        .timeout(const Duration(seconds: 12));
    return _decode(response);
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, String> fields,
    required List<http.MultipartFile> files,
    bool auth = true,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    if (auth && SessionManager.instance.token != null) {
      request.headers['Authorization'] = 'Bearer ${SessionManager.instance.token}';
    }
    request.fields.addAll(fields);
    request.files.addAll(files);

    final streamed = await request.send().timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    return _decode(response);
  }

  Future<Map<String, dynamic>> delete(String path, {bool auth = true}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final response = await http
        .delete(uri, headers: _headers(auth: auth))
        .timeout(const Duration(seconds: 12));
    return _decode(response);
  }

  Future<Uint8List> downloadBytes(String path, {bool auth = true}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final headers = <String, String>{};
    if (auth && SessionManager.instance.token != null) {
      headers['Authorization'] = 'Bearer ${SessionManager.instance.token}';
    }
    final response = await http
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 60));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }
    throw ApiException(
      'No se pudo descargar el archivo (${response.statusCode}).',
      statusCode: response.statusCode,
    );
  }

  Map<String, dynamic> _decode(http.Response response) {
    final decoded = response.body.isNotEmpty
        ? jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>
        : <String, dynamic>{};

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    final detail = decoded['detail']?.toString() ??
        'Error del servidor (${response.statusCode}).';
    throw ApiException(detail, statusCode: response.statusCode);
  }
}
