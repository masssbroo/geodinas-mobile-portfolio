import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/jadwal_model.dart';
import '../../services/api_service.dart';
import 'package:geolocator/geolocator.dart';

class BerandaTab extends StatefulWidget {
  final Function(int)? onTabChange;

  const BerandaTab({super.key, this.onTabChange});

  @override
  State<BerandaTab> createState() => _BerandaTabState();
}

class _BerandaTabState extends State<BerandaTab> {
  static const Color navyBlue = Color(0xFF0D2A5C);

  // TODO: ganti dengan IP perangkat yang sebenarnya (mis. dari DeviceInfoService).
  // Server menerima field ip_address pada PUT /jadwal-aktif.
  static const String _ipSementara = '127.0.0.1';

  bool _isLoading = true;
  String _errorMessage = '';
  List<JadwalModel> _jadwalList = [];
  String _namaPegawai = 'Pegawai';

  // kd_perjalanan jadwal yang sedang aktif di SERVER (null = belum ada / gagal dibaca)
  String? _kdPerjalananAktif;

  @override
  void initState() {
    super.initState();
    _tarikDataJadwal();
  }

  String _getGreeting() {
    var hour = DateTime.now().hour;
    if (hour < 11) {
      return 'Selamat Pagi 👋';
    } else if (hour < 15) {
      return 'Selamat Siang 👋';
    } else if (hour < 18) {
      return 'Selamat Sore 👋';
    } else {
      return 'Selamat Malam 👋';
    }
  }

  // ===========================================================================
  // DATA JADWAL (DARI API)
  // ===========================================================================
  Future<void> _tarikDataJadwal() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      final nama = prefs.getString('nama_pegawai');
      if (nama != null && nama.isNotEmpty) _namaPegawai = nama;

      // 1) Daftar penugasan dari server: GET /jadwal
      final daftar = await ApiService.getJadwal();

      // 2) Jadwal yang sedang aktif di server: GET /jadwal-aktif (null jika tidak ada/gagal)
      await _sinkronJadwalAktif(prefs);

      if (!mounted) return;
      setState(() {
        _jadwalList = daftar;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Samakan penanda "jadwal aktif" lokal dengan yang ada di server,
  // supaya Geotag membaca jadwal yang benar.
  Future<void> _sinkronJadwalAktif(SharedPreferences prefs) async {
    final aktif = await ApiService.getJadwalAktifDetail();
    final kd = aktif?['kd_perjalanan'];

    if (aktif == null || kd == null) {
      _kdPerjalananAktif = null;
      return;
    }

    _kdPerjalananAktif = kd.toString();

    final kdBuktiServer = (aktif['kdbukti'] ?? '').toString();
    final kdBuktiLokal = prefs.getString('jadwal_kdbukti') ?? '';
    final berubah = !(prefs.getBool('is_jadwal_aktif') ?? false) || kdBuktiServer != kdBuktiLokal;

    if (berubah) {
      await _simpanJadwalAktifLokal(
        prefs,
        kegiatan: (aktif['nama_kegiatan'] ?? '').toString(),
        tujuan: (aktif['tujuan'] ?? '').toString(),
        kdBukti: kdBuktiServer,
      );
      // Jadwal aktif berganti: biarkan Geotag mengambil fase (Datang/Pulang) dari server.
      await prefs.remove('jadwal_fase');
    }
  }

  Future<void> _simpanJadwalAktifLokal(
      SharedPreferences prefs, {
        required String kegiatan,
        required String tujuan,
        String? kdBukti,
      }) async {
    await prefs.setBool('is_jadwal_aktif', true);
    await prefs.setString('jadwal_kegiatan', kegiatan);
    await prefs.setString('jadwal_tujuan', tujuan);
    if (kdBukti != null && kdBukti.isNotEmpty) {
      await prefs.setString('jadwal_kdbukti', kdBukti);
      await prefs.setString('kdbukti', kdBukti);
    } else {
      await prefs.remove('jadwal_kdbukti');
      await prefs.remove('kdbukti');
    }
  }

  // ===========================================================================
  // PILIH JADWAL: PUT /jadwal-aktif
  // ===========================================================================
  Future<void> _pilihJadwal(JadwalModel jadwal) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: navyBlue),
      ),
    );

    try {
      // 1. Koordinat GPS asli (server mencatatnya sebagai jejak audit).
      final Position pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
        );
      } catch (_) {
        throw Exception('Lokasi belum didapat. Aktifkan GPS dan izinkan akses lokasi, lalu coba lagi.');
      }

      // 2. Daftarkan jadwal ini sebagai aktif di server.
      await ApiService.pilihJadwalAktif(
        kdPerjalanan: jadwal.kdPerjalanan,
        latitude: pos.latitude,
        longitude: pos.longitude,
        ipAddress: _ipSementara,
      );

      // 3. Simpan ke lokal agar GeotagTab langsung membaca jadwal ini.
      final prefs = await SharedPreferences.getInstance();
      await _simpanJadwalAktifLokal(
        prefs,
        kegiatan: jadwal.namaKegiatan,
        tujuan: jadwal.tujuan,
        kdBukti: jadwal.kdBukti,
      );
      // Jadwal baru: fase Datang/Pulang diambil ulang dari server oleh Geotag.
      await prefs.remove('jadwal_fase');

      if (!mounted) return;
      Navigator.pop(context); // Tutup loading
      setState(() => _kdPerjalananAktif = jadwal.kdPerjalanan.toString());

      _snack('Jadwal ke ${jadwal.tujuan} berhasil diaktifkan!', Colors.green);
      widget.onTabChange?.call(2); // Pindah ke tab Geotag
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // Tutup loading
      // Gagal = tampilkan pesan apa adanya dan JANGAN membuka Geotag.
      _snack(e.toString().replaceAll('Exception: ', ''), Colors.redAccent);
    }
  }

  void _snack(String pesan, Color warna) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(pesan), backgroundColor: warna));
  }

  // ===========================================================================
  // UI
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo_lpdb.png',
              height: 28,
              errorBuilder: (context, error, stackTrace) => const Icon(Icons.business, color: Colors.white),
            ),
            const SizedBox(width: 8),
            const Text(
              'LPDB',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                fontSize: 18,
              ),
            ),
          ],
        ),
        backgroundColor: navyBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Halaman Notifikasi belum tersedia')),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _tarikDataJadwal,
        color: navyBlue,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _buildHeaderPanel(),
            ),
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'JADWAL DINAS ANDA',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: _buildDaftarJadwalSliver(),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: navyBlue,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _getGreeting(),
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            _namaPegawai,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pengembangan Aplikasi dan Sistem Informasi - LPDB KUMKM',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildDaftarJadwalSliver() {
    if (_isLoading) {
      return const SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(top: 40),
            child: CircularProgressIndicator(color: navyBlue),
          ),
        ),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              const Icon(Icons.error_outline_rounded, size: 60, color: Colors.redAccent),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _errorMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _tarikDataJadwal,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(backgroundColor: navyBlue, foregroundColor: Colors.white),
              )
            ],
          ),
        ),
      );
    }

    if (_jadwalList.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(Icons.event_available_rounded, size: 80, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              const Text(
                'Belum Ada Jadwal Dinas',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              const SizedBox(height: 8),
              Text(
                'Tidak ada jadwal dinas yang ditugaskan\nuntuk Anda saat ini.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.5),
              ),
            ],
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final jadwal = _jadwalList[index];
          final statusTeks = jadwal.dapatDibuatBukti ? 'Dapat Dikerjakan' : 'Belum dapat dikerjakan';
          // PERBAIKAN: Gunakan Color murni, bukan dicast ke MaterialColor
          final Color statusWarna = jadwal.dapatDibuatBukti ? Colors.green : Colors.grey.shade600;
          final aktif = _kdPerjalananAktif != null && _kdPerjalananAktif == jadwal.kdPerjalanan.toString();

          return _buildActivityCard(
            title: jadwal.tujuan,
            subtitle: jadwal.namaKegiatan,
            status: statusTeks,
            time: '${jadwal.tanggalMulaiLabel} - ${jadwal.tanggalSelesaiLabel}',
            // PERBAIKAN: Melempar statusWarna apa adanya sebagai Color
            statusColor: statusWarna,
            aktif: aktif,
            jadwal: jadwal,
          );
        },
        childCount: _jadwalList.length,
      ),
    );
  }

  Widget _buildActivityCard({
    required String title,
    required String subtitle,
    required String status,
    required String time,
    // PERBAIKAN: Tipe diubah murni menjadi Color (bukan MaterialColor)
    required Color statusColor,
    required bool aktif,
    required JadwalModel jadwal,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: aktif ? navyBlue : Colors.grey.shade200, width: 1.5),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F4F8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.store_mall_directory_rounded, color: navyBlue, size: 24),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: navyBlue),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subtitle,
                style: const TextStyle(fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _chip(status, statusColor, statusColor.withOpacity(0.1)),
                  if (aktif) 
                    _chip('Sedang Aktif', navyBlue, navyBlue.withOpacity(0.1))
                  else
                    _chip('Sedang tidak aktif', Colors.grey.shade600, Colors.grey.shade100),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(Icons.date_range_rounded, size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        time,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: jadwal.dapatDibuatBukti
                  ? () {
                      if (aktif) {
                        widget.onTabChange?.call(2);
                      } else {
                        _pilihJadwal(jadwal);
                      }
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: navyBlue,
                disabledBackgroundColor: Colors.grey.shade300,
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.grey.shade600,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(!jadwal.dapatDibuatBukti 
                            ? 'BELUM WAKTUNYA' 
                            : (aktif ? 'LANJUTKAN DI GEOTAG' : 'KERJAKAN JADWAL INI')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String teks, Color warnaTeks, Color warnaLatar) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: warnaLatar,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        teks,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: warnaTeks),
      ),
    );
  }
}