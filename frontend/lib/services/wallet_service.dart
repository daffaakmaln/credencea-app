import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

class WalletException implements Exception {
  final String message;
  WalletException(this.message);

  @override
  String toString() => message;
}

class WalletService {
  static String _extractError(http.Response response, String fallback) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body['detail'] != null) {
        return body['detail'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  static Future<Map<String, String>> _authHeaders() async {
    final token = await AuthService.getToken();
    if (token == null) {
      throw WalletException('Sesi tidak ditemukan, silakan login kembali');
    }
    return {'Authorization': 'Bearer $token'};
  }

  /// Ambil data wallet, kartu, dan total limit/pemakaian (GET /wallet)
  static Future<Map<String, dynamic>> getWallet() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/wallet'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw WalletException(_extractError(response, 'Gagal memuat data dompet'));
  }

  /// Ambil ringkasan pemakaian & pembayaran bulanan (GET /wallet/summary?month=YYYY-MM)
  static Future<Map<String, dynamic>> getMonthlySummary(String month) async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/wallet/summary?month=$month'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw WalletException(
      _extractError(response, 'Gagal memuat ringkasan bulanan'),
    );
  }

  /// Ambil skor kredit (GET /credit-score). Mengembalikan null jika 404 (belum ada penilaian).
  static Future<Map<String, dynamic>?> getCreditScore() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/credit-score'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    if (response.statusCode == 404) {
      return null;
    }
    throw WalletException(_extractError(response, 'Gagal memuat skor kredit'));
  }

  /// Ambil jadwal jatuh tempo pembayaran bulanan (GET /payments/schedule?month=YYYY-MM)
  static Future<Map<String, dynamic>> getPaymentSchedule(String month) async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/payments/schedule?month=$month'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw WalletException(
      _extractError(response, 'Gagal memuat jadwal pembayaran'),
    );
  }

  /// Ambil analitik faktor penentu kredit untuk 1 kartu (GET /analytics/cards/{card_id})
  static Future<Map<String, dynamic>> getCardAnalytics(String cardId) async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/analytics/cards/$cardId'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw WalletException(
      _extractError(response, 'Gagal memuat analitik kartu'),
    );
  }

  /// Ambil ringkasan & aturan auto-pay (GET /autopay)
  static Future<Map<String, dynamic>> getAutopay() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/autopay'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw WalletException(
      _extractError(response, 'Gagal memuat pengaturan pembayaran otomatis'),
    );
  }

  /// Ambil daftar kartu debit sumber dana (GET /debit-cards)
  static Future<List<Map<String, dynamic>>> getDebitCards() async {
    final headers = await _authHeaders();
    final response = await http.get(
      Uri.parse('${AuthService.baseUrl}/debit-cards'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list.whereType<Map<String, dynamic>>().toList();
    }
    throw WalletException(_extractError(response, 'Gagal memuat kartu debit'));
  }

  /// Tambah kartu debit sumber dana (POST /debit-cards)
  static Future<Map<String, dynamic>> addDebitCard({
    required String bankName,
    required String cardLast4,
    required double balance,
  }) async {
    final headers = {
      ...await _authHeaders(),
      'Content-Type': 'application/json',
    };
    final response = await http.post(
      Uri.parse('${AuthService.baseUrl}/debit-cards'),
      headers: headers,
      body: jsonEncode({
        'bank_name': bankName,
        'card_last4': cardLast4,
        'balance': balance,
      }),
    );

    if (response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw WalletException(
      _extractError(response, 'Gagal menambahkan kartu debit'),
    );
  }

  /// Simpan / ubah aturan auto-pay per kartu (PUT /autopay/rules/{card_id})
  static Future<Map<String, dynamic>> updateAutopayRule(
    String cardId, {
    bool? isEnabled,
    String? debitCardId,
    String? paymentType,
    int? daysBeforeDue,
  }) async {
    final headers = {
      ...await _authHeaders(),
      'Content-Type': 'application/json',
    };
    final payload = <String, dynamic>{};
    if (isEnabled != null) payload['is_enabled'] = isEnabled;
    if (debitCardId != null) payload['debit_card_id'] = debitCardId;
    if (paymentType != null) payload['payment_type'] = paymentType;
    if (daysBeforeDue != null) payload['days_before_due'] = daysBeforeDue;

    final response = await http.put(
      Uri.parse('${AuthService.baseUrl}/autopay/rules/$cardId'),
      headers: headers,
      body: jsonEncode(payload),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw WalletException(
      _extractError(response, 'Gagal memperbarui aturan auto-pay'),
    );
  }
}
