import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'shift_reminders.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  ApiException(this.message, {this.statusCode, this.code});

  @override
  String toString() => message;
}

class ApiService {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'presensi_jwt_token';

  /// Dapat di-override dengan MockClient saat pengujian E2E.
  static http.Client httpClient = http.Client();
  static String? inMemoryTokenOverride;
  static bool skipSecureStorage = false;

  static Future<Map<String, dynamic>> cachedFeatures(String userId) async {
    if (skipSecureStorage) return {};
    try {
      final base = await ApiConfig.getBaseUrl();
      final data = await _storage.read(key: 'features:$base:$userId');
      if (data != null) return jsonDecode(data) as Map<String, dynamic>;
    } catch (_) {}
    return {};
  }

  static Future<void> cacheFeatures(
    String userId,
    Map<String, dynamic> features,
  ) async {
    if (skipSecureStorage) return;
    try {
      final base = await ApiConfig.getBaseUrl();
      await _storage.write(
        key: 'features:$base:$userId',
        value: jsonEncode(features),
      );
    } catch (_) {}
  }

  static Future<http.Response> getAuthenticatedImage(String url) async {
    return httpClient
        .get(Uri.parse(url), headers: await _authHeaders())
        .timeout(const Duration(seconds: 20));
  }

  static Future<String?> getToken() async {
    if (inMemoryTokenOverride != null) return inMemoryTokenOverride;
    if (skipSecureStorage) return null;
    return _storage.read(key: _tokenKey);
  }

  static Future<void> saveToken(String token) async {
    await ShiftReminders.sync([]);
    inMemoryTokenOverride = token;
    if (skipSecureStorage) return;
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {}
  }

  static Future<void> clearToken() async {
    await ShiftReminders.sync([]);
    inMemoryTokenOverride = null;
    if (skipSecureStorage) return;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  static Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static dynamic _decodeResponse(http.Response res) {
    final body = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }
    final err = (body is Map && body['error'] != null)
        ? body['error'].toString()
        : 'Terjadi kesalahan (HTTP ${res.statusCode})';
    final code = (body is Map && body['code'] != null)
        ? body['code'].toString()
        : null;
    throw ApiException(err, statusCode: res.statusCode, code: code);
  }

  static Future<Map<String, dynamic>> getAdminAttendance(
    int page, {
    String? query,
    String? startDate,
    String? endDate,
    bool photosOnly = false,
    bool incompleteOnly = false,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final params = <String, String>{'page': '$page', 'limit': '20'};
    if (query?.trim().isNotEmpty == true) params['q'] = query!.trim();
    if (startDate != null) params['start_date'] = startDate;
    if (endDate != null) params['end_date'] = endDate;
    if (photosOnly) params['photos'] = '1';
    if (incompleteOnly) params['incomplete'] = '1';
    final response = await httpClient
        .get(
          Uri.parse('$baseUrl/api/v1/admin/logs')
              .replace(queryParameters: params),
          headers: await _authHeaders(),
        )
        .timeout(const Duration(seconds: 12));
    return _decodeResponse(response) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> getAdminRequests({
    String status = 'Menunggu',
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final response = await httpClient
        .get(
          Uri.parse(
            '$baseUrl/api/v1/admin/requests?status=${Uri.encodeQueryComponent(status)}',
          ),
          headers: await _authHeaders(),
        )
        .timeout(const Duration(seconds: 12));
    return _decodeResponse(response) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> getMyRequests({
    String status = '',
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final query = status.isEmpty
        ? ''
        : '?status=${Uri.encodeQueryComponent(status)}';
    final response = await httpClient
        .get(
          Uri.parse('$baseUrl/api/v1/attendance/requests$query'),
          headers: await _authHeaders(),
        )
        .timeout(const Duration(seconds: 12));
    return _decodeResponse(response) as Map<String, dynamic>;
  }

  static Future<void> decideAdminRequest(
    String id,
    bool accept,
    String note,
  ) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final response = await httpClient
        .post(
          Uri.parse('$baseUrl/api/v1/admin/requests'),
          headers: await _authHeaders(),
          body: jsonEncode({'id': id, 'accept': accept, 'note': note}),
        )
        .timeout(const Duration(seconds: 12));
    _decodeResponse(response);
  }

  static Future<Map<String, dynamic>> login(
    String employeeCode,
    String password,
  ) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.post(
      Uri.parse('$baseUrl/api/v1/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'employee_code': employeeCode.trim(),
        'password': password,
        'client': 'mobile',
      }),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    if (data['token'] != null) {
      await saveToken(data['token'].toString());
    }
    return data;
  }

  static Future<Map<String, dynamic>> getMe() async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.get(
      Uri.parse('$baseUrl/api/v1/auth/me'),
      headers: await _authHeaders(),
    );
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  static Future<void> changePassword(String newPassword) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.post(
      Uri.parse('$baseUrl/api/v1/auth/change-password'),
      headers: await _authHeaders(),
      body: jsonEncode({'new_password': newPassword}),
    );
    _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> getAttendanceStatus({
    int days = 30,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.get(
      Uri.parse('$baseUrl/api/v1/attendance/status?days=$days'),
      headers: await _authHeaders(),
    );
    return _decodeResponse(res) as Map<String, dynamic>;
  }

  static Future<({List<Map<String, dynamic>> history, List<String> missing})>
  getRecap(String month) async {
    final base = await ApiConfig.getBaseUrl();
    final res = await httpClient
        .get(
          Uri.parse('$base/api/v1/attendance/recap?month=$month'),
          headers: await _authHeaders(),
        )
        .timeout(const Duration(seconds: 8));
    final data = _decodeResponse(res) as Map<String, dynamic>;
    if (data['month'] != month) throw const FormatException();
    return (
      history: (data['history'] as List).cast<Map<String, dynamic>>(),
      missing: (data['missing'] as List? ?? []).cast<String>(),
    );
  }

  static Future<Map<String, dynamic>> teamToday() async {
    final base = await ApiConfig.getBaseUrl();
    final response = await httpClient
        .get(
          Uri.parse('$base/api/v1/attendance/team'),
          headers: await _authHeaders(),
        )
        .timeout(const Duration(seconds: 10));
    return _decodeResponse(response) as Map<String, dynamic>;
  }

  static Future<List<Map<String, dynamic>>> staffRequests() async {
    final base = await ApiConfig.getBaseUrl();
    final response = await httpClient
        .get(
          Uri.parse('$base/api/v1/attendance/requests'),
          headers: await _authHeaders(),
        )
        .timeout(const Duration(seconds: 10));
    return (_decodeResponse(response)['requests'] as List)
        .cast<Map<String, dynamic>>();
  }

  static Future<void> requestAttendance(Map<String, String> form) async {
    final base = await ApiConfig.getBaseUrl();
    final response = await httpClient
        .post(
          Uri.parse('$base/api/v1/attendance/requests'),
          headers: await _authHeaders(),
          body: jsonEncode(form),
        )
        .timeout(const Duration(seconds: 15));
    _decodeResponse(response);
  }

  static Future<List<Map<String, dynamic>>> getNameRequests() async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.get(
      Uri.parse('$baseUrl/api/v1/profile/name-request'),
      headers: await _authHeaders(),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return (data['requests'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
  }

  static Future<void> submitNameRequest({
    required String requestedName,
    String reason = '',
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.post(
      Uri.parse('$baseUrl/api/v1/profile/name-request'),
      headers: await _authHeaders(),
      body: jsonEncode({
        'requested_name': requestedName.trim(),
        'reason': reason.trim(),
      }),
    );
    _decodeResponse(res);
  }

  static Future<List<Map<String, dynamic>>> getNotifications() async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.get(
      Uri.parse('$baseUrl/api/v1/notifications'),
      headers: await _authHeaders(),
    );
    final data = _decodeResponse(res) as Map<String, dynamic>;
    return (data['notifications'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
  }

  static Future<void> markNotificationsRead() async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final res = await httpClient.post(
      Uri.parse('$baseUrl/api/v1/notifications/read'),
      headers: await _authHeaders(),
    );
    _decodeResponse(res);
  }

  static Future<Map<String, dynamic>> submitAttendance({
    required String action, // 'check-in' or 'check-out'
    required File photoFile,
    required double lat,
    required double lng,
    required String address,
  }) async {
    final baseUrl = await ApiConfig.getBaseUrl();
    final token = await getToken();
    final uri = Uri.parse('$baseUrl/api/v1/attendance/$action');

    final request = http.MultipartRequest('POST', uri);
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.fields['lat'] = lat.toString();
    request.fields['lng'] = lng.toString();
    request.fields['address'] = address;
    request.files.add(
      await http.MultipartFile.fromPath('photo', photoFile.path),
    );

    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    return _decodeResponse(res) as Map<String, dynamic>;
  }
}
