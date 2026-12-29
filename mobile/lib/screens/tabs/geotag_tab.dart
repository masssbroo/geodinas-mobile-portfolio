import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

// --- Impor Layanan API ---
import '../../services/api_service.dart';

// --- Impor Widget Bersama ---
import '../../widgets/lpdb_app_bar.dart';

// --- Palet Warna ---
const _navy = Color(0xFF0D2A5C);
const _kuning = Color(0xFFF9D835);
const _biru = Color(0xFF2F7BF5);
const _bgHalaman = Color(0xFFF4F6FA);

const _bulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

// --- Key penyimpanan lokal (ditulis oleh tab Beranda saat memilih jadwal) ---
const _kAktif = 'is_jadwal_aktif';
const _kKegiatan = 'jadwal_kegiatan';
const _kTujuan = 'jadwal_tujuan';
const _kKdbukti = 'jadwal_kdbukti';
const _kFase = 'jadwal_fase';

// --- Model Data Global Bukti ---
class BuktiModel {
  BuktiModel({
    required this.bytes,
    required this.kategori,
    required this.nama,
    required this.alamat,
    required this.waktu,
    required this.lat,
    required this.lng,
    this.lokasiNo,
    this.ruangan = '',
    this.pejabat = '',
    this.jabatan = '',
    this.peserta = '',
  });

  final Uint8List bytes;
  final String kategori;
  final String nama;
  final String alamat;
  final DateTime waktu;
  final double lat;
  final double lng;
  final int? lokasiNo;
  final String ruangan;
  final String pejabat;
  final String jabatan;
  final String peserta;
  int turns = 0;
}

final ValueNotifier<List<BuktiModel>> globalBuktiData = ValueNotifier([]);
final ValueNotifier<String?> faseDariLuar = ValueNotifier<String?>(null);
final ValueNotifier<int> jadwalSinkronNotifier = ValueNotifier<int>(0);

Future<void> kembalikanFaseSetelahHapus({
  required String? utk,
  required String? kdbukti,
}) async {
  final f = utk;
  if (f == null || (f != 'd' && f != 'p')) return;

  try {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_kAktif) ?? false)) return;

    final kdAktif = (prefs.getString(_kKdbukti) ?? '').trim();
    final kdHapus = (kdbukti ?? '').trim();
    if (kdAktif.isNotEmpty && kdHapus.isNotEmpty && kdAktif != kdHapus) return;

    await prefs.setString(_kFase, f);
  } catch (_) {
    return;
  }

  faseDariLuar.value = null;
  faseDariLuar.value = f;
}

class GeotagTab extends StatefulWidget {
  const GeotagTab({super.key});

  @override
  State<GeotagTab> createState() => _GeotagTabState();
}

class _GeotagTabState extends State<GeotagTab> {
  final _picker = ImagePicker();

  Map<String, dynamic>? _jadwalAktif;
  bool _loadingJadwal = false;

  // --- LOGIKA PROGRESSIVE FORM (#1 Bukti Kunjungan) ---
  String _jenis = 'Datang';
  bool _kunciDatang = true;
  bool _kunciPulang = true;

  // Controller Form Kunjungan
  final _namaLokasiCtrl = TextEditingController(); // KHUSUS DATANG
  final _pejabatCtrl = TextEditingController();    // KHUSUS PULANG
  final _jabatanCtrl = TextEditingController();    // KHUSUS PULANG
  final _pesertaCtrl = TextEditingController();    // BISA KEDUANYA
  Uint8List? _fotoKunjungan;

  // --- FORM #2 Bukti Penginapan ---
  final _namaInapCtrl = TextEditingController();
  final _ruanganCtrl = TextEditingController();
  Uint8List? _fotoInap;
  DateTime? _inapWaktu;
  String _inapNamaLokasi = '';
  String _inapAlamat = '';
  double? _inapLat;
  double? _inapLng;

  bool _bukaKunjungan = true;
  bool _bukaInap = false;

  bool _loadingLoc = false;
  String? _locError;
  Position? _pos;
  String _namaLokasi = '';
  String _alamat = '';

  bool _loadingDialogTerbuka = false;

  @override
  void initState() {
    super.initState();
    faseDariLuar.addListener(_onFaseDariLuar);
    jadwalSinkronNotifier.addListener(_onJadwalSinkron);
    _ambilLokasi();
    _tarikJadwalAktif();
  }

  @override
  void dispose() {
    faseDariLuar.removeListener(_onFaseDariLuar);
    jadwalSinkronNotifier.removeListener(_onJadwalSinkron);
    _namaLokasiCtrl.dispose();
    _pejabatCtrl.dispose();
    _jabatanCtrl.dispose();
    _pesertaCtrl.dispose();
    _namaInapCtrl.dispose();
    _ruanganCtrl.dispose();
    super.dispose();
  }

  void _onJadwalSinkron() {
    if (!mounted) return;
    _tarikJadwalAktif();
  }

  void _onFaseDariLuar() {
    final f = faseDariLuar.value;
    if (f == null || !mounted) return;

    if (_jadwalAktif == null) {
      _tarikJadwalAktif();
      return;
    }
    setState(() => _terapkanFase(f));
  }

  void _terapkanFase(String utk) {
    if (utk == 'p') {
      _jenis = 'Pulang';
      _kunciDatang = true;
      _kunciPulang = false;
    } else {
      _jenis = 'Datang';
      _kunciDatang = false;
      _kunciPulang = true;
    }
  }

  void _bukaLoading() {
    if (_loadingDialogTerbuka) return;
    _loadingDialogTerbuka = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator(color: _navy)),
      ),
    );
  }

  void _tutupLoading() {
    if (!_loadingDialogTerbuka) return;
    _loadingDialogTerbuka = false;
    if (mounted) Navigator.of(context, rootNavigator: true).pop();
  }

  Future<void> _tarikJadwalAktif() async {
    if (!mounted) return;
    setState(() => _loadingJadwal = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final isAktif = prefs.getBool(_kAktif) ?? false;

      if (!isAktif) {
        if (!mounted) return;
        setState(() {
          _jadwalAktif = null;
          _jenis = 'Datang';
          _kunciDatang = true;
          _kunciPulang = true;
          _loadingJadwal = false;
        });
        return;
      }

      // Verifikasi ke server apakah jadwal masih aktif & belum melewati batas H+1
      Map<String, dynamic>? serverAktif;
      try {
        serverAktif = await ApiService.getJadwalAktifDetail();
        if (serverAktif == null) {
          await _bersihkanStateLokalSaja();
          return;
        }
      } catch (_) {}

      final adaFaseLokal = prefs.containsKey(_kFase);
      final faseLokal = prefs.getString(_kFase) == 'p' ? 'p' : 'd';
      final tujuanLokal =
          (serverAktif?['tujuan'] ?? prefs.getString(_kTujuan) ?? '').toString();
      final kegiatanLokal =
          (serverAktif?['nama_kegiatan'] ?? prefs.getString(_kKegiatan) ?? '')
              .toString();
      final kdBuktiLokal =
          (serverAktif?['kdbukti'] ?? prefs.getString(_kKdbukti) ?? '')
              .toString();

      if (!mounted) return;
      setState(() {
        _jadwalAktif = {
          'nama_kegiatan': kegiatanLokal,
          'tujuan': tujuanLokal,
          'kdbukti': kdBuktiLokal,
          'berikutnya': {'utk': faseLokal},
        };

        _terapkanFase(faseLokal);
        _loadingJadwal = false;
      });

      if (!adaFaseLokal && serverAktif != null) {
        final berikutnya = serverAktif['berikutnya'];
        final String? utk =
            (berikutnya is Map) ? berikutnya['utk']?.toString() : null;
        if (utk == 'd' || utk == 'p') {
          await prefs.setString(_kFase, utk!);
          if (!mounted) return;
          setState(() => _terapkanFase(utk));
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _jadwalAktif = null;
        _kunciDatang = true;
        _kunciPulang = true;
        _loadingJadwal = false;
      });
    }
  }

  Future<void> _bersihkanStateLokalSaja() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kAktif);
      await prefs.remove(_kKegiatan);
      await prefs.remove(_kTujuan);
      await prefs.remove(_kKdbukti);
      await prefs.remove('kdbukti');
      await prefs.remove(_kFase);
    } catch (_) {}

    if (!mounted) return;
    _bersihkanKunjungan();
    _bersihkanInap();

    setState(() {
      _jadwalAktif = null;
      _jenis = 'Datang';
      _kunciDatang = true;
      _kunciPulang = true;
      _bukaKunjungan = true;
      _bukaInap = false;
      _loadingJadwal = false;
    });
  }

  Future<void> _refreshStatus() async {
    if (!mounted) return;
    _ambilLokasi();
    setState(() => _loadingJadwal = true);
    try {
      final data = await ApiService.getJadwalAktifDetail();
      if (data == null) {
        await _bersihkanStateLokalSaja();
        _snack('Disinkronkan: Belum ada penugasan aktif / masa tugas H+1 telah berakhir.');
        return;
      }
    } catch (_) {}

    await _tarikJadwalAktif();
  }

  Future<void> _batalkanPenugasan() async {
    _bukaLoading();
    try {
      // Hapus status aktif di database server (SET is_aktif = 0)
      await ApiService.batalkanJadwalAktif();
    } catch (_) {
      // Tetap lanjutkan pembersihan lokal jika server sedang tidak terjangkau
    } finally {
      _tutupLoading();
    }

    await _bersihkanStateLokalSaja();
    jadwalSinkronNotifier.value++;
    _snack('Pilihan penugasan berhasil dibatalkan.');
  }

  Future<void> _ambilLokasi() async {
    if (!mounted) return;
    setState(() {
      _loadingLoc = true;
      _locError = null;
    });

    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw 'GPS belum aktif';
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }
      if (izin == LocationPermission.denied ||
          izin == LocationPermission.deniedForever) {
        throw 'Izin lokasi ditolak';
      }

      final pos = await Geolocator.getCurrentPosition(
              desiredAccuracy: LocationAccuracy.high)
          .timeout(const Duration(seconds: 20),
              onTimeout: () => throw 'Gagal mendapatkan lokasi (waktu habis)');

      var nama = 'Lokasi Saat Ini';
      var alamat =
          '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';

      try {
        final pm = await placemarkFromCoordinates(pos.latitude, pos.longitude)
            .timeout(const Duration(seconds: 10));
        if (pm.isNotEmpty) {
          final p = pm.first;
          if ((p.name ?? '').isNotEmpty) nama = p.name!;
          final bagian = [
            p.subLocality,
            p.locality,
            p.subAdministrativeArea,
            p.administrativeArea,
            p.postalCode,
            p.country
          ].where((e) => e != null && e.isNotEmpty).join(', ');
          if (bagian.isNotEmpty) alamat = bagian;
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _pos = pos;
        _namaLokasi = nama;
        _alamat = alamat;
        _loadingLoc = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _locError = e.toString().replaceAll('Exception: ', '');
        _loadingLoc = false;
      });
    }
  }

  Future<Uint8List?> _jepret() async {
    try {
      final x =
          await _picker.pickImage(source: ImageSource.camera, imageQuality: 70);
      if (x == null) return null;
      return await x.readAsBytes();
    } catch (_) {
      _snack('Kamera tidak dapat dibuka. Periksa izin kamera.',
          bgColor: Colors.redAccent);
      return null;
    }
  }

  Future<void> _ambilFotoKunjungan() async {
    final b = await _jepret();
    if (b == null || !mounted) return;
    setState(() => _fotoKunjungan = b);
  }

  Future<void> _ambilFotoInap() async {
    if (_pos == null) await _ambilLokasi();
    if (!mounted) return;
    if (_pos == null) {
      _snack('Lokasi belum didapat, foto belum bisa diambil',
          bgColor: Colors.redAccent);
      return;
    }

    final raw = await _jepret();
    if (raw == null || !mounted) return;

    final pos = _pos;
    if (pos == null) return;

    setState(() {
      _fotoInap = raw;
      _inapWaktu = DateTime.now();
      _inapNamaLokasi = _namaLokasi;
      _inapAlamat = _alamat;
      _inapLat = pos.latitude;
      _inapLng = pos.longitude;
    });
  }

  void _bersihkanKunjungan() {
    if (!mounted) return;
    setState(() {
      _fotoKunjungan = null;
      _namaLokasiCtrl.clear();
      _pejabatCtrl.clear();
      _jabatanCtrl.clear();
      _pesertaCtrl.clear();
    });
  }

  void _bersihkanInap() {
    if (!mounted) return;
    setState(() {
      _fotoInap = null;
      _inapWaktu = null;
      _inapNamaLokasi = '';
      _inapAlamat = '';
      _inapLat = null;
      _inapLng = null;
      _namaInapCtrl.clear();
      _ruanganCtrl.clear();
    });
  }

  String _rapikanPeserta(String raw) {
    return raw
        .split(RegExp(r'[,\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .join(', ');
  }

  Future<void> _simpanKunjungan() async {
    final jadwal = _jadwalAktif;
    if (jadwal == null) {
      _snack('Belum ada jadwal dinas yang dipilih dari Beranda.',
          bgColor: Colors.redAccent);
      return;
    }

    if ((_jenis == 'Datang' && _kunciDatang) ||
        (_jenis == 'Pulang' && _kunciPulang)) {
      _snack('Tahap ini belum dapat diisi.', bgColor: Colors.redAccent);
      return;
    }

    if (_fotoKunjungan == null) {
      _snack('Ambil foto bukti terlebih dahulu', bgColor: Colors.redAccent);
      return;
    }
    if (_pos == null) {
      _snack('Lokasi belum didapat. Tunggu atau tekan refresh GPS',
          bgColor: Colors.redAccent);
      return;
    }

    if (_jenis == 'Datang') {
      if (_namaLokasiCtrl.text.trim().isEmpty) {
        _snack('Nama Lokasi Tujuan wajib diisi', bgColor: Colors.redAccent);
        return;
      }
    } else {
      if (_pejabatCtrl.text.trim().isEmpty ||
          _jabatanCtrl.text.trim().isEmpty) {
        _snack('Nama dan Jabatan Pejabat wajib diisi untuk bukti Pulang',
            bgColor: Colors.redAccent);
        return;
      }
    }

    final jenisTersimpan = _jenis;
    final foto = _fotoKunjungan!;
    final pos = _pos!;

    final lokasiDatang = _namaLokasiCtrl.text.trim();
    final pejabat = _pejabatCtrl.text.trim();
    final jabatan = _jabatanCtrl.text.trim();
    final peserta = _rapikanPeserta(_pesertaCtrl.text);
    final alamat = _alamat;
    final namaLokasiSaatIni = _namaLokasi;

    _bukaLoading();
    try {
      await ApiService.simpanBuktiKunjungan(
        utk: jenisTersimpan == 'Datang' ? 'd' : 'p',
        fotoBytes: foto,
        latitude: pos.latitude,
        longitude: pos.longitude,
        namaLokasi: jenisTersimpan == 'Datang' ? lokasiDatang : null,
        namaPejabat: jenisTersimpan == 'Pulang' ? pejabat : null,
        jabatanPejabat: jenisTersimpan == 'Pulang' ? jabatan : null,
      );

      _tutupLoading();
      if (!mounted) return;

      final newBukti = BuktiModel(
        bytes: foto,
        kategori: jenisTersimpan,
        nama: jenisTersimpan == 'Datang' ? lokasiDatang : namaLokasiSaatIni,
        alamat: alamat,
        waktu: DateTime.now(),
        lat: pos.latitude,
        lng: pos.longitude,
        pejabat: jenisTersimpan == 'Pulang' ? pejabat : '',
        jabatan: jenisTersimpan == 'Pulang' ? jabatan : '',
        peserta: peserta,
      );
      globalBuktiData.value = [newBukti, ...globalBuktiData.value];

      if (jenisTersimpan == 'Pulang') {
        // JANGAN batalkan penugasan otomatis; reset fase kunjungan ke 'd'
        // agar form #2 Bukti Penginapan tetap terbuka selama masa tugas (s.d. H+1)
        const faseBerikutnya = 'd';
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kFase, faseBerikutnya);
        } catch (_) {}

        if (!mounted) return;
        setState(() => _terapkanFase(faseBerikutnya));
        _bersihkanKunjungan();
        _snack(
          'Laporan Pulang berhasil dikirim! Penugasan tetap aktif untuk Bukti Penginapan.',
          bgColor: Colors.green,
        );
      } else {
        const faseBerikutnya = 'p';
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kFase, faseBerikutnya);
        } catch (_) {}

        if (!mounted) return;
        setState(() => _terapkanFase(faseBerikutnya));
        _bersihkanKunjungan();
        _snack('Laporan Datang berhasil dikirim ke server!',
            bgColor: Colors.green);
      }
    } catch (e) {
      _tutupLoading();
      _snack(e.toString().replaceAll('Exception: ', ''),
          bgColor: Colors.redAccent);
    }
  }

  Future<void> _simpanInap() async {
    if (_jadwalAktif == null) {
      _snack('Belum ada jadwal dinas yang dipilih dari Beranda.',
          bgColor: Colors.redAccent);
      return;
    }

    final foto = _fotoInap;
    final waktu = _inapWaktu;
    final lat = _inapLat;
    final lng = _inapLng;

    if (foto == null || waktu == null || lat == null || lng == null) {
      _snack('Ambil foto bukti penginapan terlebih dahulu',
          bgColor: Colors.redAccent);
      return;
    }
    if (_ruanganCtrl.text.trim().isEmpty) {
      _snack('No. ruangan wajib diisi', bgColor: Colors.redAccent);
      return;
    }

    final alamat = _inapAlamat;
    final ruangan = _ruanganCtrl.text.trim();
    final nama = _namaInapCtrl.text.trim().isNotEmpty
        ? _namaInapCtrl.text.trim()
        : _inapNamaLokasi;

    _bukaLoading();
    try {
      await ApiService.simpanBuktiPenginapan(
        fotoBytes: foto,
        namaPenginapan: nama,
        nomorKamar: ruangan,
        latitude: lat,
        longitude: lng,
      );

      _tutupLoading();
      if (!mounted) return;

      final newBukti = BuktiModel(
        bytes: foto,
        kategori: 'Penginapan',
        nama: nama,
        alamat: alamat,
        waktu: waktu,
        lat: lat,
        lng: lng,
        ruangan: ruangan,
      );
      globalBuktiData.value = [newBukti, ...globalBuktiData.value];

      _bersihkanInap();
      _snack('Bukti Penginapan berhasil dikirim ke server!',
          bgColor: Colors.green);
    } catch (e) {
      _tutupLoading();
      _snack(e.toString().replaceAll('Exception: ', ''),
          bgColor: Colors.redAccent);
    }
  }

  void _snack(String msg, {Color bgColor = _navy}) {
    if (!mounted) return;
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating));
  }

  String _formatTanggal(DateTime d) =>
      '${d.day} ${_bulan[d.month - 1]} ${d.year}';

  String _formatWaktu(DateTime d) {
    String dua(int n) => n.toString().padLeft(2, '0');
    return '${_formatTanggal(d)} ${dua(d.hour)}:${dua(d.minute)}:${dua(d.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final isAktif = _jadwalAktif != null;

    return Scaffold(
      backgroundColor: _bgHalaman,
      appBar: LpdbAppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Sinkronisasi Status',
            onPressed: _refreshStatus,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _buildHeaderMelengkung(),
          if (_loadingJadwal)
            const LinearProgressIndicator(
              minHeight: 3,
              color: _navy,
              backgroundColor: Color(0xFFE3E8F0),
            ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _barisGps(),
                if (!isAktif) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.lock_outline_rounded,
                            color: Colors.red.shade600),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Form Input Bukti masih terkunci. Silakan pilih dan aktifkan jadwal dinas di tab Beranda terlebih dahulu.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.red.shade800,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                // Form #1 dan #2 HANYA MUNCUL jika penugasan aktif
                if (isAktif) ...[
                  const SizedBox(height: 16),
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: Colors.grey.shade300)),
                    child: Column(
                      children: [
                        _judulAkordeon(
                            '#1 Input Bukti Kunjungan',
                            _bukaKunjungan,
                            () => setState(
                                () => _bukaKunjungan = !_bukaKunjungan)),
                        _isiAkordeon(_bukaKunjungan, _kartuFormKunjungan()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: Colors.grey.shade300)),
                    child: Column(
                      children: [
                        _judulAkordeon('#2 Input Bukti Penginapan', _bukaInap,
                            () => setState(() => _bukaInap = !_bukaInap)),
                        _isiAkordeon(_bukaInap, _kartuFormInap()),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildHeaderMelengkung() {
    final isAktif = _jadwalAktif != null;

    String kegiatan = (_jadwalAktif?['nama_kegiatan'] ?? '').toString().trim();
    if (!isAktif) {
      kegiatan = 'Belum Ada Penugasan Dipilih';
    } else if (kegiatan.isEmpty) {
      kegiatan = 'Penugasan Aktif';
    }

    String tujuan = (_jadwalAktif?['tujuan'] ?? '').toString().trim();
    if (tujuan.isEmpty) tujuan = '-';
    String kdbukti = (_jadwalAktif?['kdbukti'] ?? '').toString().trim();
    if (kdbukti.isEmpty) kdbukti = '-';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      decoration: const BoxDecoration(
        color: _navy,
        borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isAktif
                  ? Colors.green.withOpacity(0.2)
                  : Colors.redAccent.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: isAktif ? Colors.green : Colors.redAccent),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isAktif
                      ? Icons.lock_open_rounded
                      : Icons.lock_outline_rounded,
                  color: isAktif ? Colors.greenAccent : Colors.redAccent,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  isAktif ? 'Penugasan Aktif' : 'Penugasan Terkunci',
                  style: TextStyle(
                      color: isAktif ? Colors.greenAccent : Colors.redAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            kegiatan,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                height: 1.3),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on, color: Colors.white70, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isAktif
                      ? 'Tujuan: $tujuan (Kode: $kdbukti)'
                      : 'Silakan pilih dan aktifkan jadwal di tab Beranda terlebih dahulu.',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ],
          ),
          if (isAktif) ...[
            const SizedBox(height: 20),
            SizedBox(
              height: 36,
              child: OutlinedButton.icon(
                onPressed: _batalkanPenugasan,
                icon: const Icon(Icons.close_rounded, size: 16),
                label: const Text('Batalkan Pilihan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            )
          ]
        ],
      ),
    );
  }

  Widget _barisGps() {
    String teks = _loadingLoc
        ? 'Mencari lokasi...'
        : (_locError ??
            (_pos != null
                ? '${_pos!.latitude.toStringAsFixed(6)}, ${_pos!.longitude.toStringAsFixed(6)}'
                : '-'));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: const Color(0xFFEAF1FA),
          borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          const Icon(Icons.location_on, color: _navy),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Koordinat GPS Saat Ini',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
                Text(teks,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: _navy)),
              ],
            ),
          ),
          IconButton(
            onPressed: _loadingLoc ? null : _ambilLokasi,
            icon: _loadingLoc
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child:
                        CircularProgressIndicator(strokeWidth: 2, color: _navy))
                : const Icon(Icons.my_location_rounded, color: _navy),
          ),
        ],
      ),
    );
  }

  Widget _judulAkordeon(String teks, bool buka, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(10), topRight: Radius.circular(10)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: _kuning,
          borderRadius: buka
              ? const BorderRadius.only(
                  topLeft: Radius.circular(10), topRight: Radius.circular(10))
              : BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(teks,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.black87)),
            AnimatedRotation(
              turns: buka ? 0 : -0.5,
              duration: const Duration(milliseconds: 250),
              child: const Icon(Icons.keyboard_arrow_up_rounded,
                  color: Colors.black87),
            )
          ],
        ),
      ),
    );
  }

  Widget _isiAkordeon(bool buka, Widget isi) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: buka
          ? SizedBox(width: double.infinity, child: isi)
          : const SizedBox(width: double.infinity),
    );
  }

  Widget _buildTombolFase({
    required String label,
    required bool isSelected,
    required bool isLocked,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: isLocked ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _navy : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: isSelected ? _navy : Colors.grey.shade300, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isSelected
                      ? Colors.white
                      : (isLocked ? Colors.grey : Colors.black87)),
            ),
            if (isLocked) ...[
              const SizedBox(width: 6),
              const Icon(Icons.lock, size: 14, color: Colors.grey),
            ]
          ],
        ),
      ),
    );
  }

  Widget _kartuFormKunjungan() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildTombolFase(
                  label: 'Datang',
                  isSelected: _jenis == 'Datang',
                  isLocked: _kunciDatang,
                  onTap: () => setState(() => _jenis = 'Datang')),
              const SizedBox(width: 12),
              _buildTombolFase(
                  label: 'Pulang',
                  isSelected: _jenis == 'Pulang',
                  isLocked: _kunciPulang,
                  onTap: () => setState(() => _jenis = 'Pulang')),
            ],
          ),
          if (_jadwalAktif != null)
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8, left: 4),
              child: Text(
                _jenis == 'Datang'
                    ? 'Tahap 1: Silakan masukkan bukti Datang terlebih dahulu. Form Pulang terkunci.'
                    : 'Tahap 1 (Datang) selesai! Silakan masukkan bukti Pulang Anda.',
                style: TextStyle(
                    fontSize: 12,
                    color: _jenis == 'Datang'
                        ? Colors.blue.shade700
                        : Colors.green.shade700,
                    fontWeight: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 8),
          _areaFoto(_fotoKunjungan, _ambilFotoKunjungan),
          const SizedBox(height: 16),
          if (_jenis == 'Datang') ...[
            _field(_namaLokasiCtrl, 'Nama Lokasi Tujuan *',
                hint: 'Contoh: Koperasi Sejahtera',
                cap: TextCapitalization.words),
            const SizedBox(height: 12),
          ] else ...[
            _field(_pejabatCtrl, 'Nama Pejabat yang Ditemui *',
                cap: TextCapitalization.words),
            const SizedBox(height: 12),
            _field(_jabatanCtrl, 'Jabatan Pejabat yang Ditemui *',
                cap: TextCapitalization.words),
            const SizedBox(height: 12),
          ],
          _field(
            _pesertaCtrl,
            'Tag Rekan Kerja (Opsional)',
            hint: 'Contoh: budi.santoso, siti.rahma',
            helper:
                'Pisahkan username dengan koma. Bukti ini akan otomatis masuk ke akun mereka.',
            cap: TextCapitalization.none,
            minLines: 1,
            maxLines: 3,
            action: TextInputAction.done,
          ),
          const SizedBox(height: 16),
          if (_jadwalAktif != null)
            _barisTombol(
                'Simpan Bukti $_jenis', _simpanKunjungan, _bersihkanKunjungan),
        ],
      ),
    );
  }

  Widget _kartuFormInap() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _areaFoto(_fotoInap, _ambilFotoInap),
          const SizedBox(height: 12),
          _panelTag(),
          const SizedBox(height: 16),
          _fieldInap(_namaInapCtrl, 'Nama Penginapan (opsional)',
              cap: TextCapitalization.words),
          const SizedBox(height: 12),
          _fieldInap(_ruanganCtrl, 'No. Ruangan / Kamar *',
              cap: TextCapitalization.characters,
              action: TextInputAction.done),
          const SizedBox(height: 16),
          _barisTombol('Simpan Bukti Penginapan', _simpanInap, _bersihkanInap),
        ],
      ),
    );
  }

  Widget _panelTag() {
    final sudahFoto = _fotoInap != null;
    final waktu = _inapWaktu != null
        ? _formatWaktu(_inapWaktu!)
        : 'Otomatis saat foto diambil';
    final alamat = sudahFoto
        ? _inapAlamat
        : (_loadingLoc
            ? 'Mencari lokasi...'
            : (_alamat.isEmpty ? '-' : _alamat));
    final lat = sudahFoto ? _inapLat : _pos?.latitude;
    final lng = sudahFoto ? _inapLng : _pos?.longitude;
    final koordinat = (lat != null && lng != null)
        ? '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}'
        : '-';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFEAF1FA),
          borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sudahFoto
                ? 'Tag waktu & lokasi (sudah menempel di foto)'
                : 'Tag waktu & lokasi (akan menempel di foto)',
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: _navy, fontSize: 13),
          ),
          const SizedBox(height: 8),
          _barisInfo(Icons.access_time, waktu),
          const SizedBox(height: 6),
          _barisInfo(Icons.location_on, alamat),
          const SizedBox(height: 6),
          _barisInfo(Icons.my_location, koordinat),
        ],
      ),
    );
  }

  Widget _barisTombol(
      String labelSimpan, VoidCallback onSimpan, VoidCallback onBersih) {
    return Row(
      children: [
        Flexible(
          child: ElevatedButton(
            onPressed: onSimpan,
            style: ElevatedButton.styleFrom(
              backgroundColor: _biru,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            child: Center(
                child: Text(labelSimpan,
                    style: const TextStyle(fontWeight: FontWeight.bold))),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: onBersih,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.black,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          child: const Text('Bersihkan',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _areaFoto(Uint8List? foto, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
            color: const Color(0xFFC8E6C9),
            borderRadius: BorderRadius.circular(8)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (foto != null)
              ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(foto, fit: BoxFit.cover))
            else
              const Center(
                  child: Icon(Icons.camera_alt_rounded,
                      size: 64, color: Colors.black26)),
            Positioned(
              top: 0,
              left: 0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(8),
                        bottomRight: Radius.circular(8))),
                child: Text(
                    foto == null
                        ? 'Klik Gambar untuk Mengambil Foto'
                        : 'Klik untuk Ambil Ulang',
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? hint,
    String? helper,
    int minLines = 1,
    int maxLines = 1,
    TextCapitalization cap = TextCapitalization.sentences,
    TextInputAction action = TextInputAction.next,
  }) {
    final aktif = _jadwalAktif != null;
    return TextField(
      controller: c,
      enabled: aktif,
      minLines: minLines,
      maxLines: maxLines,
      textCapitalization: cap,
      textInputAction: maxLines > 1 && action == TextInputAction.done
          ? TextInputAction.done
          : action,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 2,
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        filled: !aktif,
        fillColor: Colors.grey.shade100,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade400)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade400)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _navy, width: 1.5)),
      ),
    );
  }

  Widget _fieldInap(
    TextEditingController c,
    String label, {
    String? hint,
    String? helper,
    int minLines = 1,
    int maxLines = 1,
    TextCapitalization cap = TextCapitalization.sentences,
    TextInputAction action = TextInputAction.next,
  }) {
    return TextField(
      controller: c,
      enabled: true,
      minLines: minLines,
      maxLines: maxLines,
      textCapitalization: cap,
      textInputAction: maxLines > 1 && action == TextInputAction.done
          ? TextInputAction.done
          : action,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        helperMaxLines: 2,
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        filled: false,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade400)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade400)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _navy, width: 1.5)),
      ),
    );
  }

  Widget _barisInfo(IconData icon, String teks) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.black87),
        const SizedBox(width: 8),
        Expanded(
            child: Text(teks,
                style: const TextStyle(fontSize: 13, color: Colors.black87))),
      ],
    );
  }
}