// All backend calls live here. Mirrors frontend/src/api.ts, minus the vite proxy:
// the phone talks straight to the backend, so the server address is a setting.

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiResult {
  ApiResult(this.ok, this.status, this.data);
  final bool ok;
  final int status;
  final Map<String, dynamic> data;

  String? get message => data['message'] as String?;
}

const _cannotReach =
    'Can’t reach the server. Check the server address and that the backend is running.';

class Api {
  Api._();
  static final Api instance = Api._();

  static const _definedUrl = String.fromEnvironment('API_URL');
  static const _definedWeb = String.fromEnvironment('WEB_URL');
  late SharedPreferences _prefs;

  /// release builds set API_URL at build time, so the address can't be changed in the app
  static bool get serverLocked => _definedUrl.isNotEmpty;

  /// the Android emulator reaches the host machine at 10.0.2.2
  static String get defaultServer {
    if (_definedUrl.isNotEmpty) return _definedUrl;
    if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:5000';
    return 'http://localhost:5000';
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ---- settings kept on the device ----

  String get server => serverLocked
      ? _definedUrl
      : (_prefs.getString('server') ?? defaultServer);

  Future<void> setServer(String value) async {
    final cleaned = value
        .trim()
        .replaceAll(RegExp(r'/+$'), '')
        .replaceAll(RegExp(r'/api$'), '');
    if (cleaned.isEmpty) {
      await _prefs.remove('server');
    } else {
      await _prefs.setString('server', cleaned);
    }
  }

  /// where the web app lives, used to build the private links people get
  String get webUrl => _definedWeb.isNotEmpty
      ? _definedWeb
      : (_prefs.getString('web') ?? 'https://copproject.us');

  Future<void> setWebUrl(String value) async {
    final cleaned = value.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) {
      await _prefs.remove('web');
    } else {
      await _prefs.setString('web', cleaned);
    }
  }

  String? get token => _prefs.getString('token');
  Future<void> saveToken(String token) => _prefs.setString('token', token);
  Future<void> clearToken() => _prefs.remove('token');

  // ---- requests ----

  Future<ApiResult> request(String method, String path, {Object? body}) async {
    final uri = Uri.parse(
      '$server/api${path.startsWith('/') ? path : '/$path'}',
    );
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final encoded = body == null ? null : jsonEncode(body);

    http.Response response;
    try {
      switch (method) {
        case 'POST':
          response = await http
              .post(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 20));
        case 'PUT':
          response = await http
              .put(uri, headers: headers, body: encoded)
              .timeout(const Duration(seconds: 20));
        case 'DELETE':
          response = await http
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 20));
        default:
          response = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 20));
      }
    } catch (_) {
      // no connection at all. status 0 lets callers tell this apart from a server answer
      return ApiResult(false, 0, {'message': _cannotReach});
    }

    var data = <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {
      // some routes might not send json back, that's fine
    }

    // login sends { error } and the rest send { message }, so use message everywhere
    if (data['error'] != null && data['message'] == null) {
      data['message'] = data['error'];
    }

    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (!ok && response.statusCode >= 500 && data['message'] == null) {
      data['message'] = _cannotReach;
    }

    return ApiResult(ok, response.statusCode, data);
  }

  Future<ApiResult> get(String path) => request('GET', path);
  Future<ApiResult> post(String path, Object body) =>
      request('POST', path, body: body);
  Future<ApiResult> put(String path, Object body) =>
      request('PUT', path, body: body);
  Future<ApiResult> delete(String path) => request('DELETE', path);

  // ---- auth ----

  Future<ApiResult> register(
    String name,
    String email,
    String password,
    String confirm,
  ) => post('/register', {
    'name': name,
    'email': email,
    'password': password,
    'password_confirmation': confirm,
  });

  Future<ApiResult> login(String email, String password) =>
      post('/login', {'email': email, 'password': password});

  Future<ApiResult> sendResetLink(String email) =>
      post('/forgotPassword', {'email': email});

  Future<ApiResult> resendVerification(String email) =>
      post('/resendVerification', {'email': email});

  Future<ApiResult> setNewPassword(
    String token,
    String password,
    String confirm,
  ) => post('/resetPassword', {
    'token': token,
    'password': password,
    'password_confirmation': confirm,
  });
}