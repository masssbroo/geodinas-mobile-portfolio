class JadwalModel {
  final int kdPerjalanan;
  final int kdJadwal;
  final String namaKegiatan;
  final String tujuan;
  final String tanggalMulai;
  final String tanggalSelesai;
  final String tanggalMulaiLabel;
  final String tanggalSelesaiLabel;
  final int lamaHari;
  final int status;
  final bool dapatDibuatBukti;
  final String? kdBukti;

  JadwalModel({
    required this.kdPerjalanan,
    required this.kdJadwal,
    required this.namaKegiatan,
    required this.tujuan,
    required this.tanggalMulai,
    required this.tanggalSelesai,
    required this.tanggalMulaiLabel,
    required this.tanggalSelesaiLabel,
    required this.lamaHari,
    required this.status,
    required this.dapatDibuatBukti,
    this.kdBukti,
  });

  // --- Helper parsing: aman dari crash walau tipe data dari server/database berbeda ---
  static int _int(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  static bool _bool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = v?.toString().toLowerCase().trim();
    return s == 'true' || s == '1' || s == 'yes';
  }

  static String _str(dynamic v, String fallback) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? fallback : s;
  }

  factory JadwalModel.fromJson(Map<String, dynamic> json) {
    // Mendukung key 'kdbukti' atau 'kd_bukti' dari database/server
    final kd = (json['kdbukti'] ?? json['kd_bukti'])?.toString().trim();

    return JadwalModel(
      kdPerjalanan: _int(json['kd_perjalanan']),
      kdJadwal: _int(json['kd_jadwal']),
      namaKegiatan: _str(json['nama_kegiatan'], '-'),
      tujuan: _str(json['tujuan'], '-'),
      tanggalMulai: _str(json['tanggal_mulai'], ''),
      tanggalSelesai: _str(json['tanggal_selesai'], ''),
      tanggalMulaiLabel: _str(json['tanggal_mulai_label'], '-'),
      tanggalSelesaiLabel: _str(json['tanggal_selesai_label'], '-'),
      lamaHari: _int(json['lama_hari']),
      status: _int(json['status']),
      dapatDibuatBukti: _bool(json['dapat_dibuat_bukti']),
      kdBukti: (kd == null || kd.isEmpty) ? null : kd,
    );
  }

  // Konversi balik ke Map untuk kebutuhan penyimpanan SQLite jika diperlukan
  Map<String, dynamic> toJson() {
    return {
      'kd_perjalanan': kdPerjalanan,
      'kd_jadwal': kdJadwal,
      'nama_kegiatan': namaKegiatan,
      'tujuan': tujuan,
      'tanggal_mulai': tanggalMulai,
      'tanggal_selesai': tanggalSelesai,
      'tanggal_mulai_label': tanggalMulaiLabel,
      'tanggal_selesai_label': tanggalSelesaiLabel,
      'lama_hari': lamaHari,
      'status': status,
      'dapat_dibuat_bukti': dapatDibuatBukti ? 1 : 0,
      'kdbukti': kdBukti,
    };
  }
}