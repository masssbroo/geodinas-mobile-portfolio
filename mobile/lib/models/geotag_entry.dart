// lib/models/geotag_entry.dart
//
// Model kunjungan lapangan hasil geotag. Untuk saat ini datanya masih dummy
// (DummyGeotagData.daftarKunjungan). Begitu tab Geotag yang asli sudah
// dibangun (ambil lokasi GPS asli, simpan ke backend), ganti bagian ini
// dengan hasil fetch dari API/database, tapi struktur GeotagEntry di bawah
// bisa tetap dipakai supaya Input Bukti tidak perlu diubah lagi.

class GeotagEntry {
  final String id;
  String namaKoperasi;
  String alamat;
  double latitude;
  double longitude;
  final DateTime waktuKunjungan;

  /// Ditandai true setelah bukti berhasil diinput untuk kunjungan ini.
  bool sudahAdaBukti;

  GeotagEntry({
    required this.id,
    required this.namaKoperasi,
    required this.alamat,
    required this.latitude,
    required this.longitude,
    required this.waktuKunjungan,
    this.sudahAdaBukti = false,
  });

  String get koordinatText =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

/// In-memory dummy store, disimulasikan seolah-olah ini hasil kunjungan
/// yang sudah dicatat lewat tab Geotag.
/// TODO: ganti dengan data asli (local database / API) saat tab Geotag
/// sudah diimplementasikan sepenuhnya.
class DummyGeotagData {
  static List<GeotagEntry> daftarKunjungan = [
    GeotagEntry(
      id: 'GEO-001',
      namaKoperasi: 'Koperasi Sejahtera Mandiri',
      alamat: 'Jl. Merdeka No. 12, Kec. Coblong, Bandung',
      latitude: -6.89148,
      longitude: 107.61011,
      waktuKunjungan: DateTime(2026, 8, 24, 9, 30),
      sudahAdaBukti: false,
    ),
    GeotagEntry(
      id: 'GEO-002',
      namaKoperasi: 'Koperasi Tani Makmur Jaya',
      alamat: 'Jl. Raya Cileunyi No. 45, Kab. Bandung',
      latitude: -6.93245,
      longitude: 107.72130,
      waktuKunjungan: DateTime(2026, 8, 25, 13, 15),
      sudahAdaBukti: false,
    ),
    GeotagEntry(
      id: 'GEO-003',
      namaKoperasi: 'Koperasi Simpan Pinjam Berkah',
      alamat: 'Jl. Soekarno Hatta No. 88, Bandung',
      latitude: -6.92345,
      longitude: 107.68812,
      waktuKunjungan: DateTime(2026, 8, 22, 10, 0),
      sudahAdaBukti: true,
    ),
  ];

  static GeotagEntry? cariById(String id) {
    try {
      return daftarKunjungan.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  static List<GeotagEntry> get menungguBukti =>
      daftarKunjungan.where((e) => !e.sudahAdaBukti).toList()
        ..sort((a, b) => b.waktuKunjungan.compareTo(a.waktuKunjungan));

  static List<GeotagEntry> get semuaTerbaruDulu {
    final list = List<GeotagEntry>.from(daftarKunjungan);
    list.sort((a, b) => b.waktuKunjungan.compareTo(a.waktuKunjungan));
    return list;
  }

  /// Dipanggil setelah form Catat Kunjungan disubmit dengan lokasi GPS asli.
  static void tambahKunjungan(GeotagEntry entry) {
    daftarKunjungan.insert(0, entry);
  }

  /// Menghapus kunjungan berdasarkan id. Tidak menghapus BuktiEntry terkait
  /// di sini (supaya model ini tidak bergantung pada bukti_entry.dart) —
  /// penghapusan bukti terkait ditangani di layer UI (lihat geotag_tab.dart).
  static void hapusKunjungan(String id) {
    daftarKunjungan.removeWhere((e) => e.id == id);
  }

  static int get totalKunjungan => daftarKunjungan.length;

  static int get totalMenungguBukti =>
      daftarKunjungan.where((e) => !e.sudahAdaBukti).length;

  static int get totalKunjunganBulanIni {
    final now = DateTime.now();
    return daftarKunjungan
        .where((e) =>
    e.waktuKunjungan.year == now.year &&
        e.waktuKunjungan.month == now.month)
        .length;
  }
}