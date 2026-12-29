// lib/screens/profil/bantuan_screen.dart

import 'package:flutter/material.dart';
import 'profil_theme.dart';

class BantuanScreen extends StatelessWidget {
  const BantuanScreen({super.key});

  static const List<_FaqItem> _faqList = [
    _FaqItem(
      pertanyaan: 'Bagaimana cara melakukan geotag lokasi koperasi?',
      jawaban:
      'Buka tab Geotag, pastikan GPS perangkat aktif, lalu tekan tombol '
          'ambil lokasi. Titik koordinat akan otomatis tersimpan bersama '
          'bukti kunjungan Anda.',
    ),
    _FaqItem(
      pertanyaan: 'Kenapa foto bukti gagal terunggah?',
      jawaban:
      'Pastikan koneksi internet stabil dan ukuran foto tidak terlalu '
          'besar. Coba unggah ulang, atau periksa kembali di tab Riwayat '
          'apakah data sudah tersimpan.',
    ),
    _FaqItem(
      pertanyaan: 'Bagaimana cara mengubah data profil saya?',
      jawaban:
      'Masuk ke menu Profil, pilih Edit Profil, ubah data yang '
          'diperlukan, lalu tekan tombol Simpan Perubahan.',
    ),
    _FaqItem(
      pertanyaan: 'Saya lupa password akun, apa yang harus dilakukan?',
      jawaban:
      'Di halaman login, tekan "Lupa Password", lalu ikuti langkah '
          'verifikasi melalui kode OTP yang dikirimkan ke kontak terdaftar.',
    ),
    _FaqItem(
      pertanyaan: 'Apakah data yang tersimpan bisa diakses secara offline?',
      jawaban:
      'Sebagian data riwayat dapat dilihat secara offline, namun untuk '
          'mengunggah bukti dan geotag baru diperlukan koneksi internet.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProfilColors.background,
      appBar: AppBar(
        backgroundColor: ProfilColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Bantuan'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: ProfilColors.headerGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Icon(Icons.support_agent_rounded,
                    color: Colors.white, size: 28),
                SizedBox(height: 10),
                Text(
                  'Butuh bantuan lebih lanjut?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Hubungi tim Divisi Teknologi Informasi LPDB-KUMKM '
                      'melalui email atau nomor kontak di bawah.',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Pertanyaan Umum',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(_faqList.length, (index) {
            return _FaqTile(item: _faqList[index]);
          }),
          const SizedBox(height: 20),
          _buildContactTile(
            icon: Icons.email_outlined,
            label: 'it.support@lpdb.id',
          ),
          const SizedBox(height: 10),
          _buildContactTile(
            icon: Icons.phone_outlined,
            label: '(021) 000-0000',
          ),
        ],
      ),
    );
  }

  Widget _buildContactTile({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: ProfilColors.navy, size: 20),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(fontSize: 13.5, color: Color(0xFF1F2937)),
          ),
        ],
      ),
    );
  }
}

class _FaqItem {
  final String pertanyaan;
  final String jawaban;
  const _FaqItem({required this.pertanyaan, required this.jawaban});
}

class _FaqTile extends StatelessWidget {
  final _FaqItem item;
  const _FaqTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding:
          const EdgeInsets.fromLTRB(14, 0, 14, 14),
          expandedAlignment: Alignment.centerLeft,
          iconColor: ProfilColors.navy,
          collapsedIconColor: ProfilColors.textMuted,
          title: Text(
            item.pertanyaan,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1F2937),
            ),
          ),
          children: [
            Text(
              item.jawaban,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: ProfilColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}