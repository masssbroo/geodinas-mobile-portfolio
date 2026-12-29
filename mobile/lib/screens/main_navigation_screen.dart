import 'package:flutter/material.dart';

// Mengimpor ke-5 halaman tab dari dalam folder tabs/
import 'tabs/beranda_tab.dart';
import 'tabs/riwayat_tab.dart';
import 'tabs/geotag_tab.dart';
import 'tabs/input_bukti_tab.dart';
import 'tabs/profil_tab.dart';

// Data satu item navigasi bawah
class _NavItem {
  const _NavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

class MainNavigationScreen extends StatefulWidget {
  final String userName;
  final String gender;

  const MainNavigationScreen({
    super.key,
    required this.userName,
    this.gender = 'L',
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  static const Color _navy = Color(0xFF0D2A5C); // Biru LPDB

  // --- PENGATURAN EFEK ---
  static const double _skalaAktif = 1.3; // seberapa besar ikon aktif (1.0 = normal)
  static const Duration _durasi = Duration(milliseconds: 300);

  static const List<_NavItem> _items = [
    _NavItem(Icons.home_rounded, 'Beranda'),
    _NavItem(Icons.history_rounded, 'Riwayat'),
    _NavItem(Icons.pin_drop_rounded, 'Geotag'),
    _NavItem(Icons.upload_file_rounded, 'Bukti'),
    _NavItem(Icons.person_outline_rounded, 'Profil'),
  ];

  int _selectedIndex = 0;

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Daftar halaman dipindahkan ke dalam build agar bisa
    // mengirimkan callback _onItemTapped ke BerandaTab
    final List<Widget> pages = [
      BerandaTab(
        onTabChange: (index) {
          _onItemTapped(index); // Fungsi untuk berpindah otomatis ke tab lain
        },
      ),
      const RiwayatTab(),
      const GeotagTab(),
      const InputBuktiTab(),
      const ProfilTab(),
    ];

    return Scaffold(
      body: pages[_selectedIndex],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (int i = 0; i < _items.length; i++)
                  Expanded(child: _buildNavItem(i)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- ITEM NAVIGASI: IKON MEMBESAR SAAT AKTIF ---
  Widget _buildNavItem(int index) {
    final item = _items[index];
    final aktif = _selectedIndex == index;

    return InkWell(
      onTap: () => _onItemTapped(index),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Ikon membesar ke arah atas (alignment bawah) dengan sedikit pantulan
          AnimatedScale(
            scale: aktif ? _skalaAktif : 1.0,
            duration: _durasi,
            curve: Curves.easeOutBack,
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: _durasi,
              curve: Curves.easeOut,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: aktif ? _navy.withOpacity(0.10) : Colors.transparent,
              ),
              child: Icon(
                item.icon,
                size: 24,
                color: aktif ? _navy : Colors.grey.shade400,
              ),
            ),
          ),
          const SizedBox(height: 1),
          AnimatedDefaultTextStyle(
            duration: _durasi,
            style: TextStyle(
              fontSize: 12,
              height: 1.1,
              fontWeight: aktif ? FontWeight.bold : FontWeight.normal,
              color: aktif ? _navy : Colors.grey.shade400,
            ),
            child: Text(item.label),
          ),
        ],
      ),
    );
  }
}