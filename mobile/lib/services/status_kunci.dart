import 'package:flutter/foundation.dart';

import 'api_service.dart';

/// Status kunci Datang / Pulang, dihitung dari data server.
///
/// Aturan:
///  - Datang terkunci  : kalau Datang sudah ada di server.
///  - Pulang terkunci  : kalau Datang belum ada, ATAU Pulang sudah ada.
/// Akibatnya hanya satu yang bisa terbuka dalam satu waktu, jadi
/// Datang dan Pulang tidak bisa tabrakan.
class StatusKunci {
  const StatusKunci({this.adaDatang = false, this.adaPulang = false});

  final bool adaDatang;
  final bool adaPulang;

  bool get datangTerkunci => adaDatang;
  bool get pulangTerkunci => !adaDatang || adaPulang;
}

/// Dipantau oleh tab Geotag (ValueListenableBuilder) dan diisi oleh
/// tab Bukti / proses submit.
final ValueNotifier<StatusKunci> statusKunci =
ValueNotifier<StatusKunci>(const StatusKunci());

class StatusKunciService {
  static String _s(Map m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return '';
  }

  /// Hitung status dari daftar bukti hasil GET /bukti.
  static void dariDaftar(List<dynamic> data) {
    var datang = false;
    var pulang = false;

    for (final e in data) {
      if (e is! Map) continue;

      // Bukti penginapan tidak ikut aturan Datang/Pulang
      final inap = _s(e, ['nomor_kamar', 'no_kamar', 'ruangan']).isNotEmpty ||
          _s(e, ['nama_penginapan']).isNotEmpty;
      if (inap) continue;

      final utk = _s(e, ['utk', 'jenis']).toLowerCase();
      if (utk == 'd' || utk == 'datang') datang = true;
      if (utk == 'p' || utk == 'pulang') pulang = true;
    }

    statusKunci.value = StatusKunci(adaDatang: datang, adaPulang: pulang);
  }

  /// Muat ulang dari server. Kalau gagal, status lama DIPERTAHANKAN
  /// (kunci tidak bergeser hanya karena koneksi putus).
  static Future<void> muatUlang() async {
    try {
      final data = await ApiService.getDaftarBukti();
      dariDaftar(data);
    } catch (_) {}
  }
}