// lib/screens/profil/tentang_screen.dart

import 'package:flutter/material.dart';
import 'profil_theme.dart';

class TentangScreen extends StatelessWidget {
  const TentangScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProfilColors.background,
      appBar: AppBar(
        backgroundColor: ProfilColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Tentang Aplikasi'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Column(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: ProfilColors.headerGradient,
                  ),
                  alignment: Alignment.center,
                  // Ganti dengan Image.asset('assets/images/logo_lpdb.png')
                  // supaya konsisten dengan layar auth.
                  child: const Icon(
                    Icons.terrain_rounded,
                    color: Colors.white,
                    size: 44,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'GEODINAS',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: ProfilColors.navy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Versi 1.0.0',
                  style: TextStyle(fontSize: 12.5, color: ProfilColors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _buildInfoCard(
            title: 'Tentang GEODINAS',
            content:
            'GEODINAS adalah aplikasi geotagging untuk mendukung proses '
                'verifikasi dan pemantauan lapangan koperasi mitra LPDB-KUMKM. '
                'Aplikasi ini dikembangkan untuk mempermudah pencatatan lokasi, '
                'bukti kunjungan, dan pelaporan secara digital.',
          ),
          const SizedBox(height: 14),
          _buildInfoCard(
            title: 'Dikembangkan Oleh',
            content:
            'Divisi Teknologi Informasi\nLembaga Pengelola Dana Bergulir '
                'Koperasi, Usaha Kecil dan Menengah (LPDB-KUMKM)',
          ),
          const SizedBox(height: 20),
          _buildLinkTile(
            icon: Icons.description_outlined,
            label: 'Syarat & Ketentuan',
            onTap: () {},
          ),
          _buildLinkTile(
            icon: Icons.privacy_tip_outlined,
            label: 'Kebijakan Privasi',
            onTap: () {},
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              '© 2026 LPDB-KUMKM. All rights reserved.',
              style: TextStyle(fontSize: 11.5, color: ProfilColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required String title, required String content}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.55,
              color: ProfilColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: ProfilColors.navy, size: 20),
        title: Text(label, style: const TextStyle(fontSize: 13.5)),
        trailing: Icon(Icons.chevron_right_rounded,
            color: ProfilColors.textMuted.withOpacity(0.6)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}