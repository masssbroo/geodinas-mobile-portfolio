import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class AuthService {
  static const _storage = FlutterSecureStorage();
  static const String _kunciToken = 'auth_token';
  static const String _kunciNama = 'nama_pegawai';
  static const String _kunciUsername = 'username_pegawai';
  static const Duration _timeoutDuration = Duration(seconds: 20);

  static Future<Map<String, dynamic>> login({
    required String username,
    required String password,
    double latitude = -6.200000,
    double longitude = 106.816666,
    String ipAddress = '192.168.1.10',
    String deviceInfo = 'Android Device',
  }) async {
    final http.Response response;
    final cleanUsername = username.trim();

    final requestBody = {
      'username': cleanUsername,
      'password': password,
      'timezone': 'Asia/Jakarta',
      'latitude': latitude,
      'longitude': longitude,
      'ip_address': ipAddress,
      'platform': kIsWeb ? 'web' : 'android',
      'device_info': deviceInfo,
    };

    try {
      response = await http
          .post(
        Uri.parse('${ApiService.baseUrl}/auth/login'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
        body: json.encode(requestBody),
      )
          .timeout(_timeoutDuration);
    } on SocketException {
      throw Exception(
        'Gagal terhubung ke server. Pastikan Node.js dan Ngrok sedang aktif.',
      );
    } on TimeoutException {
      throw Exception(
        'Koneksi waktu habis (Timeout). Periksa kestabilan internet atau status Ngrok Anda.',
      );
    } catch (e) {
      throw Exception('Gangguan koneksi: ${e.toString()}');
    }

    if (response.statusCode == 502 || response.statusCode == 504) {
      throw Exception(
        'Server lokal tidak merespons (HTTP ${response.statusCode}). Pastikan "node server.js" sudah menyala di terminal.',
      );
    }

    Map<String, dynamic> decoded = {};
    try {
      final d = json.decode(response.body);
      if (d is Map<String, dynamic>) decoded = d;
    } catch (_) {
      throw Exception(
        'Format respon server tidak valid (HTTP ${response.statusCode}). Pastikan URL Ngrok di api_service.dart sudah terbaru.',
      );
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      final String pesanGagal = (decoded['message'] ??
          decoded['error'] ??
          'Login gagal (HTTP ${response.statusCode}).')
          .toString();
      throw Exception(pesanGagal);
    }

    final data = decoded['data'];
    String? token;

    if (data is Map) {
      token = (data['token'] ?? data['access_token'] ?? data['auth_token'])
          ?.toString();
    }
    token ??= (decoded['token'] ?? decoded['access_token'])?.toString();

    if (token == null || token.trim().isEmpty) {
      throw Exception('Token otentikasi tidak ditemukan dalam respon peladen.');
    }
    token = token.trim();

    String namaPegawai = cleanUsername;
    String tipeUser = 'pegawai';

    if (data is Map) {
      final user = data['user'];
      if (user is Map) {
        namaPegawai =
            (user['name'] ?? user['nama'] ?? cleanUsername).toString();
        tipeUser = (user['type'] ?? 'pegawai').toString();
      } else if (data['nama'] != null) {
        namaPegawai = data['nama'].toString();
      } else if (data['name'] != null) {
        namaPegawai = data['name'].toString();
      }
    }

    final prefs = await SharedPreferences.getInstance();

    final prevUser = prefs.getString(_kunciUsername);
    if (prevUser != null &&
        prevUser.toLowerCase() != cleanUsername.toLowerCase()) {
      await _bersihkanStateJadwalLokal(prefs);
    }

    await prefs.setString(_kunciToken, token);
    await prefs.setString(_kunciNama, namaPegawai);
    await prefs.setString(_kunciUsername, cleanUsername);

    try {
      await _storage.write(key: _kunciToken, value: token);
    } catch (e) {
      debugPrint('[AuthService] Gagal menulis ke secure storage: $e');
    }

    return {
      'status': 'success',
      'success': true,
      'token': token,
      'nama_pegawai': namaPegawai,
      'username': cleanUsername,
      'user': {
        'username': cleanUsername,
        'nama': namaPegawai,
        'name': namaPegawai,
        'type': tipeUser,
      },
      'message': decoded['message'] ?? 'Login berhasil.',
      'data': decoded['data'],
    };
  }

  static Future<String?> getSavedToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tPref = prefs.getString(_kunciToken);
      if (tPref != null && tPref.trim().isNotEmpty) return tPref.trim();
    } catch (_) {}

    try {
      final tSec = await _storage.read(key: _kunciToken);
      if (tSec != null && tSec.trim().isNotEmpty) return tSec.trim();
    } catch (_) {}

    return null;
  }

  static Future<String?> getSavedNamaPegawai() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kunciNama);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getSavedUsername() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kunciUsername);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isLoggedIn() async {
    final token = await getSavedToken();
    return token != null && token.isNotEmpty;
  }

  static Future<void> _bersihkanStateJadwalLokal(
      SharedPreferences prefs,
      ) async {
    await prefs.remove('is_jadwal_aktif');
    await prefs.remove('jadwal_kegiatan');
    await prefs.remove('jadwal_tujuan');
    await prefs.remove('jadwal_kdbukti');
    await prefs.remove('jadwal_fase');
  }

  static Future<void> logout() async {
    try {
      await ApiService.logout();
    } catch (_) {}

    try {
      await _storage.delete(key: _kunciToken);
      await _storage.deleteAll();
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kunciToken);
      await prefs.remove(_kunciNama);
      await prefs.remove(_kunciUsername);
      await _bersihkanStateJadwalLokal(prefs);
    } catch (_) {}
  }
}