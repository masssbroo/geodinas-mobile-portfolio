import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/jadwal_model.dart';

class ApiService {
  // Ganti dengan URL Ngrok aktif Anda (tetap akhiri dengan /api/v1)
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:3000/api/v1');

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const Duration _timeout = Duration(seconds: 20);

  static Future<String?> _getToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tPref = prefs.getString('auth_token');
      if (tPref != null && tPref.trim().isNotEmpty) return tPref.trim();
    } catch (_) {}

    try {
      final tSec = await _storage.read(key: 'auth_token');
      if (tSec != null && tSec.trim().isNotEmpty) return tSec.trim();
    } catch (_) {}

    return null;
  }

  static Future<String> _wajibToken() async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Sesi login tidak ditemukan. Silakan login ulang.');
    }
    return token;
  }

  static Map<String, String> _headers(String token, {bool jsonBody = true}) {
    return {
      if (jsonBody) 'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
      'ngrok-skip-browser-warning': 'true',
    };
  }

  static dynamic _decode(http.Response response) {
    try {
      return json.decode(response.body);
    } catch (_) {
      throw Exception(
        'Format respons server tidak valid (HTTP ${response.statusCode}). Pastikan URL Ngrok di api_service.dart sudah terbaru.',
      );
    }
  }

  static String _pesan(http.Response response, dynamic decoded, String fallback) {
    if (decoded is Map && decoded['message'] != null) {
      return decoded['message'].toString();
    }
    if (response.body.isNotEmpty && !response.body.startsWith('<')) {
      return response.body;
    }
    return '$fallback (HTTP ${response.statusCode})';
  }

  // --- 1. CEK KONEKSI SERVER ---
  static Future<bool> pingServer() async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/ping'),
            headers: {'ngrok-skip-browser-warning': 'true'},
          )
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // --- 2. JADWAL DINAS ---
  static Future<List<JadwalModel>> getJadwal() async {
    try {
      final token = await _wajibToken();
      final response = await http
          .get(Uri.parse('$baseUrl/jadwal'), headers: _headers(token))
          .timeout(_timeout);

      final decoded = _decode(response);
      if (response.statusCode == 200) {
        final rawList = decoded is Map ? (decoded['data'] ?? []) : decoded;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((item) => JadwalModel.fromJson(item))
              .toList();
        }
        return [];
      }
      throw Exception(_pesan(response, decoded, 'Gagal memuat daftar jadwal.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    } on TimeoutException {
      throw Exception('Koneksi waktu habis saat memuat jadwal.');
    }
  }

  static Future<Map<String, dynamic>?> getJadwalAktifDetail() async {
    try {
      final token = await _wajibToken();
      final response = await http
          .get(Uri.parse('$baseUrl/jadwal-aktif'), headers: _headers(token))
          .timeout(_timeout);

      final decoded = _decode(response);
      if (response.statusCode == 200) {
        final data = decoded is Map ? decoded['data'] : null;
        return data is Map<String, dynamic> ? data : null;
      }
      throw Exception(_pesan(response, decoded, 'Gagal memeriksa jadwal aktif.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  static Future<Map<String, dynamic>> pilihJadwalAktif({
    required int kdPerjalanan,
    required double latitude,
    required double longitude,
    String ipAddress = '127.0.0.1',
  }) async {
    try {
      final token = await _wajibToken();
      final response = await http
          .put(
            Uri.parse('$baseUrl/jadwal-aktif'),
            headers: _headers(token),
            body: json.encode({
              'kd_perjalanan': kdPerjalanan,
              'latitude': latitude,
              'longitude': longitude,
              'ip_address': ipAddress,
            }),
          )
          .timeout(_timeout);

      final decoded = _decode(response);
      if (response.statusCode == 200 && decoded is Map<String, dynamic>) {
        return decoded;
      }
      throw Exception(_pesan(response, decoded, 'Gagal mengaktifkan jadwal dinas.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  static Future<void> batalkanJadwalAktif() async {
    try {
      final token = await _wajibToken();
      final response = await http
          .delete(Uri.parse('$baseUrl/jadwal-aktif'), headers: _headers(token))
          .timeout(_timeout);

      if (response.statusCode != 200) {
        final decoded = _decode(response);
        throw Exception(_pesan(response, decoded, 'Gagal membatalkan penugasan.'));
      }
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  // --- 3. SIMPAN BUKTI KUNJUNGAN & PENGINAPAN ---
  static Future<Map<String, dynamic>> simpanBuktiKunjungan({
    required String utk,
    required Uint8List fotoBytes,
    required double latitude,
    required double longitude,
    String? namaLokasi,
    String? namaPejabat,
    String? jabatanPejabat,
    String? peserta,
  }) async {
    try {
      final token = await _wajibToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/bukti/kunjungan'),
      );
      request.headers.addAll(_headers(token, jsonBody: false));

      request.fields['utk'] = utk;
      request.fields['latitude'] = latitude.toString();
      request.fields['longitude'] = longitude.toString();
      if (namaLokasi != null && namaLokasi.isNotEmpty) {
        request.fields['nama_lokasi'] = namaLokasi;
      }
      if (namaPejabat != null && namaPejabat.isNotEmpty) {
        request.fields['nama_pejabat'] = namaPejabat;
      }
      if (jabatanPejabat != null && jabatanPejabat.isNotEmpty) {
        request.fields['jabatan_pejabat'] = jabatanPejabat;
      }
      if (peserta != null && peserta.isNotEmpty) {
        request.fields['tag'] = peserta;
      }

      request.files.add(
        http.MultipartFile.fromBytes(
          'foto',
          fotoBytes,
          filename: 'kunjungan_${utk}_${DateTime.now().millisecondsSinceEpoch}.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );

      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      final decoded = _decode(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return decoded is Map<String, dynamic> ? decoded : {};
      }
      throw Exception(_pesan(response, decoded, 'Gagal mengirim bukti kunjungan.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  static Future<Map<String, dynamic>> simpanBuktiPenginapan({
    required Uint8List fotoBytes,
    required String namaPenginapan,
    required String nomorKamar,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final token = await _wajibToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/bukti/penginapan'),
      );
      request.headers.addAll(_headers(token, jsonBody: false));

      request.fields['nama_penginapan'] = namaPenginapan;
      request.fields['nomor_kamar'] = nomorKamar;
      request.fields['latitude'] = latitude.toString();
      request.fields['longitude'] = longitude.toString();

      request.files.add(
        http.MultipartFile.fromBytes(
          'foto',
          fotoBytes,
          filename: 'penginapan_${DateTime.now().millisecondsSinceEpoch}.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );

      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      final decoded = _decode(response);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return decoded is Map<String, dynamic> ? decoded : {};
      }
      throw Exception(_pesan(response, decoded, 'Gagal mengirim bukti penginapan.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  // --- 4. DAFTAR BUKTI & RIWAYAT ---
  static Future<List<dynamic>> getDaftarBukti() async {
    try {
      final token = await _wajibToken();
      final response = await http
          .get(Uri.parse('$baseUrl/bukti'), headers: _headers(token))
          .timeout(_timeout);

      final decoded = _decode(response);
      if (response.statusCode == 200) {
        final data = decoded is Map ? (decoded['data'] ?? decoded) : decoded;
        if (data is List) return data;
        if (data is Map) {
          for (final k in ['data', 'items', 'bukti', 'list']) {
            if (data[k] is List) return data[k] as List;
          }
        }
        return [];
      }
      throw Exception(_pesan(response, decoded, 'Gagal memuat daftar bukti.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  static Future<Map<String, dynamic>> getRiwayat({int page = 1}) async {
    try {
      final token = await _wajibToken();
      final response = await http
          .get(Uri.parse('$baseUrl/riwayat?page=$page'), headers: _headers(token))
          .timeout(_timeout);

      final decoded = _decode(response);
      if (response.statusCode == 200) {
        final data = decoded is Map ? (decoded['data'] ?? decoded) : decoded;
        return data is Map<String, dynamic> ? data : {};
      }
      throw Exception(_pesan(response, decoded, 'Gagal memuat riwayat.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  static Future<bool> hapusBukti({
    required String kdbukti,
    required String sub,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final token = await _wajibToken();
      final response = await http
          .delete(
            Uri.parse('$baseUrl/riwayat/$kdbukti/$sub'),
            headers: _headers(token),
            body: json.encode({'latitude': latitude, 'longitude': longitude}),
          )
          .timeout(_timeout);

      final decoded = _decode(response);
      if (response.statusCode == 200) return true;
      throw Exception(_pesan(response, decoded, 'Gagal menghapus bukti.'));
    } on SocketException {
      throw Exception('Gagal terhubung ke server. Periksa internet / Ngrok.');
    }
  }

  static String getFotoUrl(String kdbukti, String sub) {
    return '$baseUrl/riwayat/$kdbukti/$sub/foto';
  }

  // --- 5. LOGOUT ---
  static Future<void> logout() async {
    try {
      final token = await _getToken();
      if (token != null) {
        await http
            .post(Uri.parse('$baseUrl/auth/logout'), headers: _headers(token))
            .timeout(const Duration(seconds: 5));
      }
    } catch (_) {}

    try {
      await _storage.deleteAll();
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}
  }
}