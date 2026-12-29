// lib/models/bukti_entry.dart
//
// Model bukti lapangan yang dilampirkan ke satu GeotagEntry.
// Masih disimpan di memory (DummyBuktiData). TODO: begitu backend siap,
// upload foto + data form ke server saat submit, lalu simpan hasilnya
// (termasuk URL foto) alih-alih bytes mentah.

import 'dart:typed_data';
import 'geotag_entry.dart';

class BuktiEntry {
  final String id;
  final String geotagId;
  final String namaKoperasi;
  final String alamat;
  final double latitude;
  final double longitude;
  String kategori;
  String catatan;
  List<Uint8List> fotoList;
  final DateTime waktuInput;

  BuktiEntry({
    required this.id,
    required this.geotagId,
    required this.namaKoperasi,
    required this.alamat,
    required this.latitude,
    required this.longitude,
    required this.kategori,
    required this.catatan,
    required this.fotoList,
    required this.waktuInput,
  });
}

class DummyBuktiData {
  static List<BuktiEntry> daftarBukti = [];

  /// Dipanggil setelah form Tambah Bukti disubmit.
  static void tambahBukti(BuktiEntry bukti) {
    daftarBukti.insert(0, bukti);
    final geotag = DummyGeotagData.cariById(bukti.geotagId);
    if (geotag != null) {
      geotag.sudahAdaBukti = true;
    }
  }

  /// Menghapus bukti berdasarkan id. Kalau tidak ada bukti lain yang
  /// terhubung ke kunjungan yang sama, status kunjungan itu otomatis
  /// dikembalikan jadi "menunggu bukti".
  static void hapusBukti(String id) {
    final index = daftarBukti.indexWhere((b) => b.id == id);
    if (index == -1) return;

    final geotagId = daftarBukti[index].geotagId;
    daftarBukti.removeAt(index);

    final geotag = DummyGeotagData.cariById(geotagId);
    if (geotag != null) {
      final masihAdaBuktiLain =
      daftarBukti.any((b) => b.geotagId == geotagId);
      if (!masihAdaBuktiLain) {
        geotag.sudahAdaBukti = false;
      }
    }
  }

  static List<BuktiEntry> get terbaruDulu {
    final list = List<BuktiEntry>.from(daftarBukti);
    list.sort((a, b) => b.waktuInput.compareTo(a.waktuInput));
    return list;
  }
}

const List<String> kategoriBuktiOptions = [
  'Verifikasi Lapangan',
  'Survei Awal',
  'Monitoring Berkala',
  'Pencairan Dana',
  'Lainnya',
];