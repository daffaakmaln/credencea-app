import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

class LoanException implements Exception {
  final String message;
  LoanException(this.message);

  @override
  String toString() => message;
  //test
}

class LoanService {
  static String _extractError(http.Response response, String fallback) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body['detail'] != null) {
        return body['detail'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  /// Ambil daftar pengajuan pinjaman milik user yang login (GET /loans/my)
  static Future<List<Map<String, dynamic>>> getMyLoans() async {
    final token = await AuthService.getToken();
    if (token == null) {
      throw LoanException('Sesi tidak ditemukan, silakan login kembali');
    }

    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/loans/my'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    }
    throw LoanException(
      _extractError(response, 'Gagal memuat riwayat pinjaman'),
    );
  }

  /// Kirim pengajuan pinjaman baru (POST /loans)
  static Future<Map<String, dynamic>> submitLoan(
    Map<String, dynamic> payload,
  ) async {
    final token = await AuthService.getToken();
    if (token == null) {
      throw LoanException('Sesi tidak ditemukan, silakan login kembali');
    }

    final response = await http.post(
      Uri.parse('${AuthService.baseUrl}/loans'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(payload),
    );

    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw LoanException(
      _extractError(
        response,
        'Gagal mengirim pengajuan (${response.statusCode})',
      ),
    );
  }
}
