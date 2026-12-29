// lib/screens/profil/notifikasi_screen.dart

import 'package:flutter/material.dart';
import 'profil_theme.dart';

class NotifikasiScreen extends StatefulWidget {
  const NotifikasiScreen({super.key});

  @override
  State<NotifikasiScreen> createState() => _NotifikasiScreenState();
}

class _NotifikasiScreenState extends State<NotifikasiScreen> {
  // TODO: simpan preferensi ini ke local storage (SharedPreferences) atau
  // backend, supaya tidak reset tiap buka aplikasi.
  bool _notifPush = true;
  bool _notifEmail = false;
  bool _notifPengingatGeotag = true;
  bool _notifUpdateStatus = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProfilColors.background,
      appBar: AppBar(
        backgroundColor: ProfilColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Notifikasi'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildSectionCard(
            title: 'Umum',
            children: [
              _buildSwitchTile(
                icon: Icons.phone_iphone_rounded,
                title: 'Notifikasi Push',
                subtitle: 'Terima notifikasi langsung di perangkat',
                value: _notifPush,
                onChanged: (v) => setState(() => _notifPush = v),
              ),
              _buildSwitchTile(
                icon: Icons.email_outlined,
                title: 'Notifikasi Email',
                subtitle: 'Terima ringkasan melalui email',
                value: _notifEmail,
                onChanged: (v) => setState(() => _notifEmail = v),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSectionCard(
            title: 'Aktivitas GEODINAS',
            children: [
              _buildSwitchTile(
                icon: Icons.location_on_outlined,
                title: 'Pengingat Geotag',
                subtitle: 'Ingatkan saya untuk melakukan geotag',
                value: _notifPengingatGeotag,
                onChanged: (v) => setState(() => _notifPengingatGeotag = v),
              ),
              _buildSwitchTile(
                icon: Icons.fact_check_outlined,
                title: 'Update Status Verifikasi',
                subtitle: 'Beri tahu saat status bukti berubah',
                value: _notifUpdateStatus,
                onChanged: (v) => setState(() => _notifUpdateStatus = v),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: ProfilColors.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ProfilColors.navy.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: ProfilColors.navy, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: ProfilColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: ProfilColors.navy,
          ),
        ],
      ),
    );
  }
}