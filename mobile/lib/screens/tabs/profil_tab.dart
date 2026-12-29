import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/auth_service.dart';
import '../login_screen.dart';

class ProfilTab extends StatefulWidget {
  const ProfilTab({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  State<ProfilTab> createState() => _ProfilTabState();
}

class _ProfilTabState extends State<ProfilTab> {
  static const Color navyBlue = Color(0xFF0D2A5C);
  static const Color lightBlue = Color(0xFF3B82C4);
  static const Color bgHalaman = Color(0xFFF4F6FA);

  bool _notifikasi = true;

  // State untuk menampung data profil dinamis
  String _nama = 'Memuat...';
  String _username = '-';
  String _divisi = 'Pengembangan Aplikasi dan Sistem Informasi - LPDB KUMKM';
  String _email = '-';

  @override
  void initState() {
    super.initState();
    _loadProfilData();
  }

  // --- MENGAMBIL DATA PROFIL DARI PENYIMPANAN LOKAL ---
  Future<void> _loadProfilData() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    setState(() {
      _nama = prefs.getString('nama_pegawai') ?? 'Pegawai LPDB';
      _username = prefs.getString('username') ?? '-';
      _divisi = prefs.getString('divisi') ?? 'Pengembangan Aplikasi dan Sistem Informasi - LPDB KUMKM';
      _email = prefs.getString('email') ?? '-';
    });
  }

  // --- LOGIKA PEMBUATAN INISIAL NAMA ---
  String get _inisial {
    final bagian = _nama.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    if (bagian.isEmpty) return '?';
    final list = bagian.toList();
    if (list.length == 1) return list.first[0].toUpperCase();
    return (list.first[0] + list[1][0]).toUpperCase();
  }

  Future<void> _konfirmasiLogout() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Keluar dari akun?', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Anda perlu login lagi untuk memakai GeoDinas.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (yakin != true || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: navyBlue)),
    );

    await AuthService.logout();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
          (Route<dynamic> route) => false,
    );
  }

  void _tentang() {
    showAboutDialog(
      context: context,
      applicationName: 'GeoDinas Mobile',
      applicationVersion: '1.0.0',
      applicationLegalese: 'Divisi TSI - LPDB KUMKM',
      children: const [
        SizedBox(height: 12),
        Text('Aplikasi geotagging dan bukti kunjungan dinas pegawai LPDB-KUMKM.'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgHalaman,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionTitle('Informasi Akun'),
                  _buildCardContainer(
                    Column(
                      children: [
                        _buildInfoRow(Icons.badge_outlined, 'Nama', _nama),
                        const Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _buildInfoRow(Icons.person_outline_rounded, 'Username', _username),
                        const Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _buildInfoRow(Icons.apartment_outlined, 'Unit Kerja', _divisi),
                        const Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _buildInfoRow(Icons.email_outlined, 'Email', _email),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  _buildSectionTitle('Pengaturan'),
                  _buildCardContainer(
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      leading: const Icon(Icons.notifications_none_rounded, color: navyBlue, size: 26),
                      title: const Text('Notifikasi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: navyBlue)),
                      subtitle: Text('Pengingat jadwal dinas', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                      trailing: CupertinoSwitch(
                        activeColor: navyBlue,
                        value: _notifikasi,
                        onChanged: (v) => setState(() => _notifikasi = v),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  _buildSectionTitle('Pusat Bantuan & Panduan'),
                  _buildCardContainer(
                    const Column(
                      children: [
                        _FaqItem(
                          tanya: '1. Cara memulai pelaporan dinas',
                          jawab: 'Buka tab Beranda. Anda akan melihat daftar penugasan aktif. Tekan tombol "Pilih & Aktifkan" pada penugasan yang sesuai. Setelah aktif, Anda baru bisa melaporkan kunjungan di tab Geotag.',
                        ),
                        Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _FaqItem(
                          tanya: '2. Urutan mengisi bukti Kunjungan (Datang & Pulang)',
                          jawab: 'Pelaporan dilakukan berurutan. Anda wajib mengisi form "Datang" terlebih dahulu di menu Geotag. Setelah form Datang berhasil dikirim, form "Pulang" akan terbuka secara otomatis.',
                        ),
                        Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _FaqItem(
                          tanya: '3. Cara mengisi form Penginapan',
                          jawab: 'Buka tab Geotag, lalu klik panel judul "#2 Input Bukti Penginapan". Ambil foto bukti (kamar/hotel), ketik Nomor Ruangan, lalu tekan Simpan. Ini bisa dilakukan terpisah dari form Kunjungan.',
                        ),
                        Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _FaqItem(
                          tanya: '4. Cara menghapus laporan yang salah',
                          jawab: 'Buka tab Bukti, cari foto laporan yang ingin dihapus, lalu tekan ikon tempat sampah merah. Jika Anda menghapus bukti Datang, form Pulang di tab Geotag akan kembali terkunci hingga Anda mengulang bukti Datang.',
                        ),
                        Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _FaqItem(
                          tanya: '5. Kenapa tab Geotag mengatakan "Tidak Ada Penugasan"?',
                          jawab: 'Itu terjadi jika Anda belum mengaktifkan jadwal dari tab Beranda, atau penugasan tersebut sudah Anda selesaikan secara utuh (sudah lapor Datang & Pulang).',
                        ),
                        Divider(height: 1, color: Color(0xFFEEEEEE)),
                        _FaqItem(
                          tanya: '6. Lokasi GPS tidak ditemukan / kurang akurat',
                          jawab: 'Pastikan fitur Lokasi (GPS) aktif di HP Anda dan izinkan aplikasi mengakses lokasi. Jika masih gagal, berdirilah di area terbuka tanpa atap, lalu tekan tombol ikon Target/Refresh di dalam kolom GPS tab Geotag.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildCardContainer(
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      leading: const Icon(Icons.info_outline_rounded, color: navyBlue, size: 24),
                      title: const Text('Tentang Aplikasi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: navyBlue)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                      onTap: _tentang,
                    ),
                  ),
                  const SizedBox(height: 32),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _konfirmasiLogout,
                      icon: const Icon(Icons.power_settings_new_rounded),
                      label: const Text('Keluar Aplikasi', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade200, width: 1.5),
                        backgroundColor: Colors.red.shade50,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'GeoDinas Mobile v1.0.0',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 32,
        bottom: 40,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lightBlue, navyBlue],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: CircleAvatar(
              radius: 42,
              backgroundColor: Colors.white,
              child: Text(
                _inisial,
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: navyBlue),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _nama,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
              ),
              child: Text(
                _divisi,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Text(
        title,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: navyBlue, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildCardContainer(Widget child) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFF0F4F8), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: navyBlue, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black87)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqItem extends StatelessWidget {
  final String tanya;
  final String jawab;

  const _FaqItem({required this.tanya, required this.jawab});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        iconColor: const Color(0xFF0D2A5C),
        collapsedIconColor: Colors.grey,
        // Tambahkan tilePadding agar pinggiran seragam
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: const Color(0xFFF0F4F8), borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.help_outline_rounded, color: Color(0xFF0D2A5C), size: 20),
        ),
        title: Text(tanya, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0D2A5C))),
        // Sesuaikan padding kiri agar teks jawaban sejajar persis di bawah teks pertanyaan
        childrenPadding: const EdgeInsets.only(left: 60, right: 16, bottom: 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(jawab, style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.4)),
        ],
      ),
    );
  }
}