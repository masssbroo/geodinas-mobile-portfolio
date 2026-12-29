import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';

import '../../services/api_service.dart';
import '../../widgets/lpdb_app_bar.dart'; 
import 'geotag_tab.dart'; 

class _ItemBukti {
  _ItemBukti({
    required this.label,
    required this.nama,
    required this.alamat,
    required this.waktu,
    this.kdbukti,
    this.sub,
    this.utk,
    this.ruangan = '',
    this.pejabat = '',
    this.jabatan = '',
    this.peserta = '',
    this.bytes,
    this.fotoUrl,
    this.lokal,
  });

  // Kunci record di server (null untuk data lokal)
  final String? kdbukti;
  final String? sub;

  // 'd' = Datang, 'p' = Pulang, null = penginapan / tidak diketahui
  final String? utk;

  final String label;
  final String nama;
  final String alamat;
  final DateTime? waktu;
  final String ruangan;
  final String pejabat;
  final String jabatan;
  final String peserta;
  final Uint8List? bytes; 
  final String? fotoUrl; 
  final BuktiModel? lokal; 

  bool get dariServer => (kdbukti ?? '').isNotEmpty && (sub ?? '').isNotEmpty;
  String? get kunci => dariServer ? '$kdbukti/$sub' : null;
}

class InputBuktiTab extends StatefulWidget {
  const InputBuktiTab({super.key});

  @override
  State<InputBuktiTab> createState() => _InputBuktiTabState();
}

class _InputBuktiTabState extends State<InputBuktiTab> {
  static const Color navyBlue = Color(0xFF0D2A5C);
  
  // Mengambil root host dinamis dari ApiService.baseUrl (Ngrok / Server aktif)
  static String get _rootHost {
    final uri = Uri.parse(ApiService.baseUrl);
    return '${uri.scheme}://${uri.authority}/';
  }

  List<_ItemBukti> _server = [];
  bool _loading = false;
  bool _serverOk = false;
  String? _error;
  int _lastLocalCount = 0;
  
  final Set<String> _sedangHapus = {};
  String? _authToken; 

  @override
  void initState() {
    super.initState();
    _lastLocalCount = globalBuktiData.value.length;
    globalBuktiData.addListener(_onLokalBerubah);
    _muat();
  }

  @override
  void dispose() {
    globalBuktiData.removeListener(_onLokalBerubah);
    super.dispose();
  }

  void _onLokalBerubah() {
    final n = globalBuktiData.value.length;
    if (n > _lastLocalCount) _muat();
    _lastLocalCount = n;
  }

  // --- MENGAMBIL TOKEN LOKAL UNTUK HEADER GAMBAR ---
  Future<void> _ambilToken() async {
    try {
      const storage = FlutterSecureStorage();
      _authToken = await storage.read(key: 'auth_token');

      if (_authToken == null || _authToken!.isEmpty) {
        final semua = await storage.readAll();
        for (final e in semua.entries) {
          if (e.key.toLowerCase().contains('token') && e.value.isNotEmpty) {
            _authToken = e.value;
            break;
          }
        }
      }

      if (_authToken == null || _authToken!.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        for (final k in prefs.getKeys()) {
          if (k.toLowerCase().contains('token')) {
            _authToken = prefs.getString(k);
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('[BuktiTab] Error saat mengambil token: $e');
    }
  }

  Future<void> _muat() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    
    await _ambilToken(); 

    try {
      final data = await ApiService.getDaftarBukti();
      
      final items = data
          .whereType()
          .map((e) => _dariServer(Map<String, dynamic>.from(e)))
          .toList();
          
      if (!mounted) return;
      setState(() {
        _server = items;
        _serverOk = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _serverOk = false;
        _loading = false;
      });
    }
  }

  Future<void> _konfirmasiHapus(_ItemBukti b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus bukti ini?'),
        content: Text(
          b.dariServer
              ? 'Data "${b.nama}" akan dihapus permanen dari server dan tidak bisa dikembalikan. '
                  'Lokasi Anda saat ini akan dicatat sebagai jejak audit.'
              : 'Data "${b.nama}" akan dihapus dari perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const Text('Hapus', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (ok != true) return;
    await _hapus(b);
  }

  Future<Position> _ambilPosisi() async {
    final aktif = await Geolocator.isLocationServiceEnabled();
    if (!aktif) {
      throw Exception('GPS tidak aktif. Aktifkan lokasi lalu coba lagi.');
    }

    var izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.denied) {
      izin = await Geolocator.requestPermission();
    }
    if (izin == LocationPermission.denied ||
        izin == LocationPermission.deniedForever) {
      throw Exception(
          'Izin lokasi ditolak. Izinkan akses lokasi untuk menghapus bukti.');
    }

    return Geolocator.getCurrentPosition().timeout(
      const Duration(seconds: 20),
      onTimeout: () =>
          throw Exception('Gagal mendapatkan lokasi (waktu habis).'),
    );
  }

  Future<void> _hapus(_ItemBukti b) async {
    if (!b.dariServer) {
      if (b.lokal != null) {
        final newList = List<BuktiModel>.from(globalBuktiData.value)
          ..remove(b.lokal);
        globalBuktiData.value = newList;
      }
      return;
    }

    final kunci = b.kunci!;
    setState(() => _sedangHapus.add(kunci));
    try {
      final pos = await _ambilPosisi();

      final berhasil = await ApiService.hapusBukti(
        kdbukti: b.kdbukti!,
        sub: b.sub!,
        latitude: pos.latitude,
        longitude: pos.longitude,
      );
      if (!berhasil) {
        throw Exception('Server menolak penghapusan data.');
      }

      await kembalikanFaseSetelahHapus(utk: b.utk, kdbukti: b.kdbukti);

      if (!mounted) return;
      setState(() => _sedangHapus.remove(kunci));

      if (b.utk == 'd') {
        _snack(
            'Bukti Datang dihapus. Pulang tetap terkunci sampai Datang dikirim ulang.');
      } else if (b.utk == 'p') {
        _snack(
            'Bukti Pulang dihapus. Datang tetap terkunci sampai Pulang dikirim ulang.');
      } else {
        _snack('Bukti berhasil dihapus.');
      }

      await _muat();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sedangHapus.remove(kunci));
      _snack('Gagal menghapus: ${e.toString().replaceAll('Exception: ', '')}',
          error: true);
    }
  }

  void _snack(String pesan, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: error ? Colors.redAccent : navyBlue,
      ),
    );
  }

  static String _s(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty) return v.toString().trim();
    }
    return '';
  }

  _ItemBukti _dariServer(Map<String, dynamic> m) {
    final utk = _s(m, ['utk', 'jenis']).toLowerCase();
    final kamar = _s(m, ['nomor_kamar', 'no_kamar', 'ruangan']);
    final namaInap = _s(m, ['nama_penginapan']);
    final adaInap = kamar.isNotEmpty || namaInap.isNotEmpty;

    String kategori;
    String? kodeFase;
    if (adaInap) {
      kategori = 'Penginapan';
    } else if (utk == 'd' || utk == 'datang') {
      kategori = 'Datang';
      kodeFase = 'd';
    } else if (utk == 'p' || utk == 'pulang') {
      kategori = 'Pulang';
      kodeFase = 'p';
    } else {
      kategori = '';
    }

    final label = kategori == 'Penginapan'
        ? 'Bukti Penginapan'
        : (kategori.isEmpty ? 'Bukti Kunjungan' : '$kategori Tujuan Lokasi');

    var foto = _s(m, ['foto_url', 'url_foto', 'foto', 'path_foto', 'file_foto', 'gambar']);
    if (foto.isNotEmpty) {
      if (foto.startsWith('http://localhost') ||
          foto.startsWith('http://127.0.0.1')) {
        final uri = Uri.parse(foto);
        foto = _rootHost + uri.path.replaceFirst(RegExp(r'^/'), '');
      } else if (!foto.startsWith('http')) {
        foto = _rootHost + foto.replaceFirst(RegExp(r'^/'), '');
      } else if (foto.startsWith('http://') && foto.contains('ngrok')) {
        foto = foto.replaceFirst('http://', 'https://');
      }
    }

    final waktuStr = _s(m, ['waktu', 'created_at', 'tanggal', 'tgl', 'updated_at']);
    final kd = _s(m, ['kdbukti', 'kd_bukti', 'kode_bukti']);
    final sb = _s(m, ['sub', 'sub_bukti', 'subbukti']);

    return _ItemBukti(
      kdbukti: kd.isEmpty ? null : kd,
      sub: sb.isEmpty ? null : sb,
      utk: kodeFase,
      label: label,
      nama: _s(m, ['nama_lokasi', 'nama_penginapan', 'tujuan', 'nama']).isEmpty
          ? '-'
          : _s(m, ['nama_lokasi', 'nama_penginapan', 'tujuan', 'nama']),
      alamat: _s(m, ['alamat', 'lokasi']).isNotEmpty
          ? _s(m, ['alamat', 'lokasi'])
          : '${_s(m, ['latitude'])}, ${_s(m, ['longitude'])}',
      waktu: DateTime.tryParse(waktuStr)?.toLocal(),
      ruangan: kamar,
      pejabat: _s(m, ['nama_pejabat', 'pejabat']),
      jabatan: _s(m, ['jabatan_pejabat', 'jabatan']),
      peserta: _s(m, ['peserta', 'tag_peserta']),
      fotoUrl: foto.isEmpty ? null : foto,
    );
  }

  _ItemBukti _dariLokal(BuktiModel b) {
    return _ItemBukti(
      label: b.kategori == 'Penginapan' ? 'Bukti Penginapan' : '${b.kategori} Tujuan Lokasi',
      nama: b.nama,
      alamat: b.alamat,
      waktu: b.waktu,
      ruangan: b.ruangan,
      pejabat: b.pejabat,
      jabatan: b.jabatan,
      peserta: b.peserta,
      bytes: b.bytes,
      lokal: b,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: LpdbAppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Muat ulang dari server',
            onPressed: _loading ? null : _muat,
          ),
        ],
      ),
      body: ValueListenableBuilder<List<BuktiModel>>(
        valueListenable: globalBuktiData,
        builder: (context, daftarLokal, _) {
          final List<_ItemBukti> items =
              _serverOk ? _server : daftarLokal.map(_dariLokal).toList();
          final tampilLokal = !_serverOk && items.isNotEmpty;

          return RefreshIndicator(
            color: navyBlue,
            onRefresh: _muat,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _buildHeaderPanel(),
                if (_loading)
                  const LinearProgressIndicator(
                    minHeight: 3,
                    color: navyBlue,
                    backgroundColor: Color(0xFFE3E8F0),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) _bannerError(_error!, tampilLokal),
                      if (items.isEmpty && !_loading && _error == null) _kosong(),
                      for (final it in items) _buildBuktiCard(it),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeaderPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
      decoration: const BoxDecoration(
        color: navyBlue,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daftar Bukti Tersimpan',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Bukti kunjungan dan penginapan Anda tersimpan di sini.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _bannerError(String pesan, bool tampilLokal) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tampilLokal
                  ? 'Gagal memuat dari server: $pesan\nMenampilkan data yang tersimpan di perangkat ini.'
                  : 'Gagal memuat dari server: $pesan',
              style: const TextStyle(fontSize: 12.5, color: Colors.black87, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kosong() {
    return Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Column(
        children: [
          Icon(Icons.folder_open_rounded, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          const Text('Belum ada bukti tersimpan.',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
          const SizedBox(height: 8),
          Text(
            'Lakukan pengisian form Datang/Pulang atau Penginapan\ndi menu Geotag untuk menambahkan bukti ke sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildBuktiCard(_ItemBukti b) {
    String dua(int n) => n.toString().padLeft(2, '0');
    const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final w = b.waktu;
    final formatWaktu = w == null
        ? '-'
        : '${w.day} ${bulan[w.month - 1]} ${w.year} ${dua(w.hour)}:${dua(w.minute)}';

    final sedangHapus = b.kunci != null && _sedangHapus.contains(b.kunci);
    final bisaHapus = b.dariServer || b.lokal != null;

    final String valPejabat = b.pejabat.trim();
    final String valJabatan = b.jabatan.trim();
    final String valPeserta = b.peserta.trim();

    final bool adaPejabat =
        valPejabat.isNotEmpty && valPejabat != '-' && valPejabat != 'null';
    final bool adaPeserta =
        valPeserta.isNotEmpty && valPeserta != '-' && valPeserta != 'null';

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 320,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(color: Colors.black87),
                Center(child: _gambar(b)),
                Positioned(
                  top: 12,
                  left: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: navyBlue.withOpacity(0.85),
                      borderRadius: const BorderRadius.only(topRight: Radius.circular(8), bottomRight: Radius.circular(8)),
                    ),
                    child: Text(b.label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                ),
                if (bisaHapus)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Row(
                      children: [
                        if (b.lokal != null) ...[
                          _tombolFoto(Icons.rotate_left, Colors.black54, () {
                            b.lokal!.turns = (b.lokal!.turns + 3) % 4;
                            globalBuktiData.value = List.from(globalBuktiData.value);
                          }),
                          const SizedBox(width: 6),
                          _tombolFoto(Icons.rotate_right, Colors.black54, () {
                            b.lokal!.turns = (b.lokal!.turns + 1) % 4;
                            globalBuktiData.value = List.from(globalBuktiData.value);
                          }),
                          const SizedBox(width: 6),
                        ],
                        sedangHapus
                            ? Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: Colors.redAccent.withOpacity(0.9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.all(9),
                                child: const CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : _tombolFoto(
                                Icons.delete_outline,
                                Colors.redAccent.withOpacity(0.9),
                                () => _konfirmasiHapus(b),
                              ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.nama.toUpperCase(),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: navyBlue)),
                const Divider(height: 24, color: Color(0xFFEEEEEE)),
                if (b.ruangan.isNotEmpty) ...[
                  _barisInfo(Icons.meeting_room_outlined, 'No. Ruangan/Kamar: ${b.ruangan}'),
                  const SizedBox(height: 10),
                ],
                _barisInfo(Icons.location_on_outlined, b.alamat),
                const SizedBox(height: 10),
                _barisInfo(Icons.access_time_rounded, formatWaktu),
                
                if (adaPejabat) ...[
                  const SizedBox(height: 10),
                  _barisInfo(Icons.person_outline, valJabatan.isEmpty || valJabatan == '-' ? valPejabat : '$valPejabat\n$valJabatan'),
                ],
                
                if (adaPeserta) ...[
                  const SizedBox(height: 10),
                  _barisInfo(Icons.group_outlined, 'Peserta: $valPeserta'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- LOGIKA MENAMPILKAN GAMBAR & PENYISIPAN TOKEN ---
  Widget _gambar(_ItemBukti b) {
    if (b.bytes != null) {
      return RotatedBox(
        quarterTurns: b.lokal?.turns ?? 0,
        child: Image.memory(b.bytes!, fit: BoxFit.contain),
      );
    }
    
    if (b.fotoUrl != null) {
      return FutureBuilder<String?>(
        future: _getTokenForImage(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          final tokenStr = snapshot.data ?? _authToken;
          final Map<String, String> imageHeaders = {
            'ngrok-skip-browser-warning': 'true',
            if (tokenStr != null && tokenStr.isNotEmpty)
              'Authorization': 'Bearer $tokenStr',
          };

          return Image.network(
            b.fotoUrl!,
            fit: BoxFit.contain,
            headers: imageHeaders,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(
                    child: CircularProgressIndicator(color: Colors.white)),
            errorBuilder: (context, error, stackTrace) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.broken_image_outlined,
                    color: Colors.white54, size: 48),
                const SizedBox(height: 8),
                const Text('Akses Ditolak / URL Salah',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    b.fotoUrl!,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: Colors.redAccent, fontSize: 10),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tokenStr != null
                      ? '(Token Tersedia)'
                      : '(Token Tidak Ditemukan)',
                  style: TextStyle(
                      color: tokenStr != null
                          ? Colors.greenAccent
                          : Colors.orangeAccent,
                      fontSize: 11),
                ),
              ],
            ),
          );
        },
      );
    }
    
    return const Icon(Icons.image_not_supported_outlined, color: Colors.white54, size: 48);
  }

  // Fungsi khusus untuk mengambil token secara asinkron sebelum render gambar
  Future<String?> _getTokenForImage() async {
    try {
      const storage = FlutterSecureStorage();
      String? t = await storage.read(key: 'auth_token');
      if (t != null && t.isNotEmpty) return t;

      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys()) {
        if (k.toLowerCase().contains('token')) return prefs.getString(k);
      }
    } catch (_) {}
    return null;
  }

  Widget _tombolFoto(IconData icon, Color warna, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _barisInfo(IconData icon, String teks) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 10),
        Expanded(child: Text(teks, style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.4))),
      ],
    );
  }
}