import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
  
}

class AuthService {
  static String get baseUrl {
    return 'http://127.0.0.1:8000';
  }

  static const _tokenKey = 'access_token';
  static const _roleKey = 'user_role';

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<void> _saveSession(String token, String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_roleKey, role);
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_roleKey);
  }

  static String _extractError(http.Response response, String fallback) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body['detail'] != null) {
        return body['detail'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  /// Register user baru (POST /auth/register)
  static Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': fullName.trim(),
        'email': email.trim(),
        'password': password,
      }),
    );

    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw AuthException(_extractError(response, 'Registrasi gagal (${response.statusCode})'));
  }

  /// Login user (POST /auth/login - OAuth2 form-urlencoded)
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'username': email.trim(),
        'password': password,
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      await _saveSession(
        data['access_token'] as String,
        (data['role'] ?? 'user').toString(),
      );
      return data;
    }
    throw AuthException(_extractError(response, 'Login gagal (${response.statusCode})'));
  }

  /// Ambil profil user yang sedang login (GET /auth/me)
  static Future<Map<String, dynamic>> getMe() async {
    final token = await getToken();
    if (token == null) {
      throw AuthException('Sesi tidak ditemukan, silakan login kembali');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    if (response.statusCode == 401) {
      await clearSession();
    }
    throw AuthException(_extractError(response, 'Gagal memuat profil'));
  }

  /// Logout dan revoke token di backend (POST /auth/logout)
  static Future<void> logout() async {
    final token = await getToken();
    if (token != null) {
      try {
        await http.post(
          Uri.parse('$baseUrl/auth/logout'),
          headers: {'Authorization': 'Bearer $token'},
        );
      } catch (_) {
        // Tetap bersihkan sesi lokal meski koneksi gagal
      }
    }
    await clearSession();
  }
}
