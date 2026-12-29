// lib/models/user_dummy.dart (dipindah dari lib/screens/profil/)
//
// Model & data dummy sementara untuk fitur Profil.
// Ganti bagian `DummyUserData.current` dengan hasil fetch dari API/Auth
// service asli begitu backend sudah siap.

import 'dart:typed_data';

class UserProfile {
  final String nama;
  final String email;
  final String noHp;
  final String jabatan;
  final String instansi;
  final DateTime bergabungSejak;

  const UserProfile({
    required this.nama,
    required this.email,
    required this.noHp,
    required this.jabatan,
    required this.instansi,
    required this.bergabungSejak,
  });

  /// Inisial untuk avatar, contoh: "Hardy Pratama" -> "HP"
  String get inisial {
    final parts = nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  UserProfile copyWith({
    String? nama,
    String? email,
    String? noHp,
    String? jabatan,
    String? instansi,
  }) {
    return UserProfile(
      nama: nama ?? this.nama,
      email: email ?? this.email,
      noHp: noHp ?? this.noHp,
      jabatan: jabatan ?? this.jabatan,
      instansi: instansi ?? this.instansi,
      bergabungSejak: bergabungSejak,
    );
  }
}

/// Simple in-memory holder supaya perubahan dari Edit Profil bisa
/// langsung terlihat di halaman Profil tanpa perlu backend dulu.
/// Nanti ganti dengan state management / service call yang sesungguhnya.
class DummyUserData {
  static UserProfile current = UserProfile(
    nama: 'Bang Hardy Pratama',
    email: 'hardy.pratama@lpdb.id',
    noHp: '0812-3456-7890',
    jabatan: 'Intern - Divisi Teknologi Informasi',
    instansi: 'LPDB-KUMKM',
    bergabungSejak: DateTime(2026, 8, 1),
  );

  /// Byte foto profil yang dipilih user dari galeri/file/kamera.
  /// Masih disimpan di memory saja (hilang saat app di-restart).
  /// TODO: setelah backend siap, upload bytes ini ke server saat dipilih,
  /// simpan URL-nya, lalu load dari NetworkImage alih-alih MemoryImage.
  static Uint8List? photoBytes;
}