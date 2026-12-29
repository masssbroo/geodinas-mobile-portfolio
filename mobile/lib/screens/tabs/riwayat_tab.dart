import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../models/jadwal_model.dart';
import '../../services/api_service.dart';
import '../../widgets/lpdb_app_bar.dart';
import 'geotag_tab.dart';

// --- MODEL DATA TIMELINE (DIISI MURNI DARI RESPONS API) ---
class TimelineDinas {
  String namaLokasi;
  String alamat;
  DateTime date;
  String? datangJam;
  String? datangPeserta;
  String? pulangJam;
  String? pulangPeserta;
  String? pejabat;
  String? jabatan;
  DateTime? rawDatang;
  DateTime? rawPulang;
  String? kdBukti;
  String? datangSub;
  String? pulangSub;

  TimelineDinas({
    required this.namaLokasi,
    required this.alamat,
    required this.date,
    this.kdBukti,
  });

  String get durasi {
    if (rawDatang != null && rawPulang != null) {
      final diff = rawPulang!.difference(rawDatang!);
      if (diff.inMinutes < 0) return '-';
      if (diff.inMinutes < 60) return '${diff.inMinutes} mnt';
      return '${diff.inHours} jam ${diff.inMinutes % 60} mnt';
    }
    return '-';
  }
}

class TimelinePenginapan {
  String namaPenginapan;
  String alamat;
  DateTime date;
  String jam;
  String ruangan;
  String? kdBukti;
  String? sub;

  TimelinePenginapan({
    required this.namaPenginapan,
    required this.alamat,
    required this.date,
    required this.jam,
    required this.ruangan,
    this.kdBukti,
    this.sub,
  });
}

class RiwayatTab extends StatefulWidget {
  const RiwayatTab({super.key});

  @override
  State<RiwayatTab> createState() => _RiwayatTabState();
}

class _RiwayatTabState extends State<RiwayatTab> {
  static const Color navyBlue = Color(0xFF0D2A5C);

  // --- STATE KALENDER & FILTER ---
  DateTime _selectedDate = DateTime.now();
  DateTime _displayMonth = DateTime.now();
  int _selectedTab = 0; // 0 = Dinas, 1 = Penginapan

  // --- STATE DATA API ---
  bool _isLoading = true;
  bool _sedangHapus = false;
  String? _errorMsg;

  List<JadwalModel> _jadwalList = [];
  JadwalModel? _selectedJadwal;

  List<TimelineDinas> _semuaDinas = [];
  List<TimelinePenginapan> _semuaPenginapan = [];

  final List<String> _namaBulan = [
    '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  final List<String> _namaHari = [
    '', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
  ];

  @override
  void initState() {
    super.initState();
    _muatDataDariAPI();
  }

  // --- LOGIKA MENARIK SEMUA DATA DARI SERVER ---
  Future<void> _muatDataDariAPI() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      // 1. Tarik Daftar Penugasan (Untuk Dropdown di Header)
      List<JadwalModel> listJadwal = [];
      try {
        listJadwal = await ApiService.getJadwal();
      } catch (e) {
        debugPrint('[RiwayatTab] Gagal memuat jadwal dropdown: $e');
      }

      // 2. Cek jadwal yang sedang aktif di server agar dropdown otomatis mengarah ke sana
      int? kdPerjalananAktif;
      try {
        final aktifDetail = await ApiService.getJadwalAktifDetail();
        final rawKd = aktifDetail?['kd_perjalanan'];
        if (rawKd != null) {
          kdPerjalananAktif = int.tryParse(rawKd.toString());
        }
      } catch (_) {}

      // 3. Tarik Daftar Bukti (Untuk Calendar & Timeline Data)
      final dataRaw = await ApiService.getDaftarBukti();

      final Map<String, TimelineDinas> mapDinas = {};
      final List<TimelinePenginapan> listPenginapan = [];

      for (var item in dataRaw) {
        if (item is! Map) continue;
        final m = Map<String, dynamic>.from(item);

        final utk = _s(m, ['utk', 'jenis']).toLowerCase();
        final kamar = _s(m, ['nomor_kamar', 'no_kamar', 'ruangan']);
        final namaInap = _s(m, ['nama_penginapan']);
        final isPenginapan = kamar.isNotEmpty || namaInap.isNotEmpty;

        final waktuStr =
            _s(m, ['waktu', 'created_at', 'tanggal', 'tgl', 'updated_at']);
        final date = DateTime.tryParse(waktuStr)?.toLocal() ?? DateTime.now();
        final jam =
            '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

        final nama = _s(m, ['nama_lokasi', 'nama_penginapan', 'tujuan', 'nama']);
        final alamat = _s(m, ['alamat', 'lokasi']).isNotEmpty
            ? _s(m, ['alamat', 'lokasi'])
            : '${_s(m, ['latitude'])}, ${_s(m, ['longitude'])}';
        final peserta = _s(m, ['peserta', 'tag_peserta']);
        final kd = _s(m, ['kdbukti', 'kd_bukti', 'id_bukti']);
        final sub = _s(m, ['sub', 'sub_bukti', 'subbukti']);

        if (isPenginapan) {
          listPenginapan.add(TimelinePenginapan(
            namaPenginapan: nama.isNotEmpty ? nama : '-',
            alamat: alamat,
            date: date,
            jam: jam,
            ruangan: kamar,
            kdBukti: kd,
            sub: sub,
          ));
        } else {
          // Menggabungkan Bukti Datang & Pulang ke dalam 1 Objek berdasarkan kdbukti, Tanggal, & Lokasi
          final key =
              '${kd}_${date.year}-${date.month}-${date.day}_${nama.trim().toLowerCase()}';
          if (!mapDinas.containsKey(key)) {
            mapDinas[key] = TimelineDinas(
              namaLokasi: nama.isNotEmpty ? nama : '-',
              alamat: alamat,
              date: date,
              kdBukti: kd,
            );
          }

          if (utk == 'd' || utk == 'datang') {
            mapDinas[key]!.datangJam = jam;
            mapDinas[key]!.datangPeserta = peserta;
            mapDinas[key]!.rawDatang = date;
            mapDinas[key]!.datangSub = sub;
          } else if (utk == 'p' || utk == 'pulang') {
            mapDinas[key]!.pulangJam = jam;
            mapDinas[key]!.pulangPeserta = peserta;
            mapDinas[key]!.pejabat = _s(m, ['nama_pejabat', 'pejabat']);
            mapDinas[key]!.jabatan = _s(m, ['jabatan_pejabat', 'jabatan']);
            mapDinas[key]!.rawPulang = date;
            mapDinas[key]!.pulangSub = sub;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _jadwalList = listJadwal;

        if (_jadwalList.isNotEmpty) {
          if (_selectedJadwal != null) {
            final cocok = _jadwalList
                .where((j) => j.kdPerjalanan == _selectedJadwal!.kdPerjalanan)
                .toList();
            _selectedJadwal = cocok.isNotEmpty ? cocok.first : _jadwalList.first;
          } else if (kdPerjalananAktif != null) {
            final aktifMatch = _jadwalList
                .where((j) => j.kdPerjalanan == kdPerjalananAktif)
                .toList();
            _selectedJadwal =
                aktifMatch.isNotEmpty ? aktifMatch.first : _jadwalList.first;
          } else {
            _selectedJadwal = _jadwalList.first;
          }
        } else {
          _selectedJadwal = null;
        }

        _semuaDinas = mapDinas.values.toList();
        _semuaPenginapan = listPenginapan;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Filter dinas sesuai jadwal yang sedang dipilih di dropdown
  List<TimelineDinas> get _dinasTerfilter {
    if (_jadwalList.isEmpty || _selectedJadwal == null) return _semuaDinas;
    final kd = (_selectedJadwal!.kdBukti ?? '').trim();
    if (kd.isEmpty) return [];
    return _semuaDinas.where((e) => (e.kdBukti ?? '').trim() == kd).toList();
  }

  // Filter penginapan sesuai jadwal yang sedang dipilih di dropdown
  List<TimelinePenginapan> get _penginapanTerfilter {
    if (_jadwalList.isEmpty || _selectedJadwal == null) return _semuaPenginapan;
    final kd = (_selectedJadwal!.kdBukti ?? '').trim();
    if (kd.isEmpty) return [];
    return _semuaPenginapan
        .where((e) => (e.kdBukti ?? '').trim() == kd)
        .toList();
  }

  String _s(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return '';
  }

  bool _isSameDay(DateTime d1, DateTime d2) {
    return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
  }

  bool _hasDataOnDate(DateTime date) {
    final hasDinas = _dinasTerfilter.any((e) => _isSameDay(e.date, date));
    final hasInap = _penginapanTerfilter.any((e) => _isSameDay(e.date, date));
    return hasDinas || hasInap;
  }

  // --- HAPUS BUKTI PULANG VIA API ---
  Future<void> _konfirmasiHapusPulang(TimelineDinas dinas) async {
    final kd = (dinas.kdBukti ?? '').trim();
    final sub = (dinas.pulangSub ?? '').trim();
    if (kd.isEmpty || sub.isEmpty) {
      _snack('Kode bukti Pulang tidak ditemukan.', error: true);
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus bukti Pulang?'),
        content: Text(
          'Bukti Pulang untuk "${dinas.namaLokasi}" akan dihapus dari server dan tahap Pulang di tab Geotag akan dibuka kembali.',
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

    if (ok != true || !mounted) return;

    setState(() => _sedangHapus = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('GPS belum aktif. Aktifkan lokasi lalu coba lagi.');
      }
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }
      if (izin == LocationPermission.denied ||
          izin == LocationPermission.deniedForever) {
        throw Exception('Izin lokasi ditolak.');
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw Exception('Gagal mendapatkan lokasi.'),
      );

      final berhasil = await ApiService.hapusBukti(
        kdbukti: kd,
        sub: sub,
        latitude: pos.latitude,
        longitude: pos.longitude,
      );

      if (!berhasil) {
        throw Exception('Server menolak penghapusan bukti.');
      }

      await kembalikanFaseSetelahHapus(utk: 'p', kdbukti: kd);

      if (!mounted) return;
      setState(() => _sedangHapus = false);
      _snack('Bukti Pulang berhasil dihapus.');
      await _muatDataDariAPI();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sedangHapus = false);
      _snack('Gagal menghapus: ${e.toString().replaceAll('Exception: ', '')}',
          error: true);
    }
  }

  void _snack(String pesan, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(pesan),
          backgroundColor: error ? Colors.redAccent : Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // --- NAVIGASI MINI CALENDAR ---
  void _prevMonth() {
    setState(() =>
        _displayMonth = DateTime(_displayMonth.year, _displayMonth.month - 1, 1));
  }

  void _nextMonth() {
    setState(() =>
        _displayMonth = DateTime(_displayMonth.year, _displayMonth.month + 1, 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: LpdbAppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan Riwayat',
            onPressed: _isLoading ? null : _muatDataDariAPI,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: navyBlue,
        onRefresh: _muatDataDariAPI,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDropdownHeader(),
                  _buildMiniCalendar(),
                  _buildSelectedDateLabel(),
                  _buildSegmentedToggle(),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            _buildTimelineContent(),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  // --- 1. DROPDOWN HEADER (LOKASI & RENTANG TANGGAL DARI API JADWAL) ---
  Widget _buildDropdownHeader() {
    if (_jadwalList.isEmpty) {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: const Row(
          children: [
            Icon(Icons.location_off_outlined, size: 20, color: Colors.grey),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Tidak ada jadwal dinas ditemukan',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<JadwalModel>(
          value: _selectedJadwal,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              color: Colors.black87),
          items: _jadwalList.map((JadwalModel jadwal) {
            final mulai = jadwal.tanggalMulaiLabel.trim();
            final selesai = jadwal.tanggalSelesaiLabel.trim();
            final labelTanggal = (mulai.isNotEmpty && selesai.isNotEmpty)
                ? '$mulai - $selesai'
                : (mulai.isNotEmpty ? mulai : selesai);

            return DropdownMenuItem<JadwalModel>(
              value: jadwal,
              child: Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 20, color: Colors.black87),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      labelTanggal.isNotEmpty
                          ? '${jadwal.tujuan} • $labelTanggal'
                          : jadwal.tujuan,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.black87,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (JadwalModel? newValue) {
            if (newValue != null) {
              setState(() {
                _selectedJadwal = newValue;
                // Jika jadwal yang dipilih sudah memiliki riwayat bukti, arahkan kalender ke tanggal terbarunya
                final kd = (newValue.kdBukti ?? '').trim();
                if (kd.isNotEmpty) {
                  final tanggalBukti = [
                    ..._semuaDinas
                        .where((e) => (e.kdBukti ?? '').trim() == kd)
                        .map((e) => e.date),
                    ..._semuaPenginapan
                        .where((e) => (e.kdBukti ?? '').trim() == kd)
                        .map((e) => e.date),
                  ];
                  if (tanggalBukti.isNotEmpty) {
                    tanggalBukti.sort((a, b) => b.compareTo(a));
                    _selectedDate = tanggalBukti.first;
                    _displayMonth = DateTime(
                        _selectedDate.year, _selectedDate.month, 1);
                  }
                }
              });
            }
          },
        ),
      ),
    );
  }

  // --- 2. MINI CALENDAR (INTERAKTIF & TITIK DATA API) ---
  Widget _buildMiniCalendar() {
    final daysInMonth =
        DateTime(_displayMonth.year, _displayMonth.month + 1, 0).day;
    final firstWeekday =
        DateTime(_displayMonth.year, _displayMonth.month, 1).weekday; // 1 = Senin

    final List<Widget> gridCells = [];
    const List<String> weekdays = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];

    for (var day in weekdays) {
      gridCells.add(Center(
          child: Text(day,
              style: TextStyle(
                  color: Colors.grey.shade400,
                  fontSize: 12,
                  fontWeight: FontWeight.bold))));
    }

    for (int i = 1; i < firstWeekday; i++) {
      gridCells.add(const SizedBox());
    }

    for (int i = 1; i <= daysInMonth; i++) {
      final currentDate =
          DateTime(_displayMonth.year, _displayMonth.month, i);
      final isSelected = _isSameDay(currentDate, _selectedDate);
      final hasData = !_isLoading && _hasDataOnDate(currentDate);

      gridCells.add(
        GestureDetector(
          onTap: () => setState(() => _selectedDate = currentDate),
          child: Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isSelected ? navyBlue : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$i',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.black87,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                if (hasData)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : navyBlue,
                      shape: BoxShape.circle,
                    ),
                  )
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_namaBulan[_displayMonth.month]} ${_displayMonth.year}',
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.black54),
              ),
              Row(
                children: [
                  InkWell(
                    onTap: _prevMonth,
                    child: const Icon(Icons.chevron_left_rounded,
                        color: Colors.black54),
                  ),
                  const SizedBox(width: 16),
                  InkWell(
                    onTap: _nextMonth,
                    child: const Icon(Icons.chevron_right_rounded,
                        color: Colors.black54),
                  ),
                ],
              )
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: gridCells,
          ),
        ),
      ],
    );
  }

  // --- 3. LABEL TANGGAL TERPILIH DI BAWAH KALENDER ---
  Widget _buildSelectedDateLabel() {
    final hari = _namaHari[_selectedDate.weekday];
    final tgl =
        '${_selectedDate.day} ${_namaBulan[_selectedDate.month]} ${_selectedDate.year}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Text(
        '$hari, $tgl',
        style: const TextStyle(
            fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
      ),
    );
  }

  // --- 4. SEGMENTED TOGGLE (DINAS / PENGINAPAN) ---
  Widget _buildSegmentedToggle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedTab = 0),
              borderRadius:
                  const BorderRadius.horizontal(left: Radius.circular(9)),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _selectedTab == 0 ? navyBlue : Colors.transparent,
                  borderRadius:
                      const BorderRadius.horizontal(left: Radius.circular(9)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.business_center_outlined,
                        size: 16,
                        color: _selectedTab == 0
                            ? Colors.white
                            : Colors.grey.shade600),
                    const SizedBox(width: 8),
                    Text('Dinas',
                        style: TextStyle(
                            color: _selectedTab == 0
                                ? Colors.white
                                : Colors.grey.shade600,
                            fontWeight: FontWeight.bold,
                            fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedTab = 1),
              borderRadius:
                  const BorderRadius.horizontal(right: Radius.circular(9)),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _selectedTab == 1 ? navyBlue : Colors.transparent,
                  borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(9)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.hotel_outlined,
                        size: 16,
                        color: _selectedTab == 1
                            ? Colors.white
                            : Colors.grey.shade600),
                    const SizedBox(width: 8),
                    Text('Penginapan',
                        style: TextStyle(
                            color: _selectedTab == 1
                                ? Colors.white
                                : Colors.grey.shade600,
                            fontWeight: FontWeight.bold,
                            fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- 5. TIMELINE CONTENT (DATA BUKTI API) ---
  Widget _buildTimelineContent() {
    if (_isLoading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(child: CircularProgressIndicator(color: navyBlue)),
        ),
      );
    }

    if (_errorMsg != null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Gagal memuat data:\n$_errorMsg',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.redAccent)),
        ),
      );
    }

    if (_selectedTab == 0) {
      final listDinas = _dinasTerfilter
          .where((e) => _isSameDay(e.date, _selectedDate))
          .toList();
      if (listDinas.isEmpty) return _buildEmptyState();
      return SliverList(
          delegate: SliverChildBuilderDelegate(
              (c, i) => _buildCardDinas(listDinas[i], i + 1),
              childCount: listDinas.length));
    } else {
      final listInap = _penginapanTerfilter
          .where((e) => _isSameDay(e.date, _selectedDate))
          .toList();
      if (listInap.isEmpty) return _buildEmptyState();
      return SliverList(
          delegate: SliverChildBuilderDelegate(
              (c, i) => _buildCardPenginapan(listInap[i], i + 1),
              childCount: listInap.length));
    }
  }

  Widget _buildEmptyState() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 32),
        child: Column(
          children: [
            Icon(Icons.event_busy_rounded,
                size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('Tidak ada riwayat pada tanggal ini',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  // --- KARTU TIMELINE DINAS ---
  Widget _buildCardDinas(TimelineDinas dinas, int index) {
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$index. ${dinas.namaLokasi}',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.black87)),
          const SizedBox(height: 4),
          Text(dinas.alamat,
              style: TextStyle(
                  fontSize: 11, color: Colors.grey.shade400, height: 1.4)),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildTimePoint('Datang', dinas.datangJam),
              Expanded(
                child: Column(
                  children: [
                    Icon(Icons.corporate_fare_rounded,
                        size: 16, color: Colors.grey.shade600),
                    const SizedBox(height: 4),
                    _buildDashedLine(),
                    const SizedBox(height: 4),
                    Text(dinas.durasi,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: navyBlue)),
                  ],
                ),
              ),
              _buildTimePoint('Pulang', dinas.pulangJam),
            ],
          ),
          const Divider(height: 32, color: Color(0xFFEEEEEE)),
          _buildDetailRow('DATANG',
              'Tag peserta : ${(dinas.datangPeserta?.isEmpty ?? true) ? 'Tidak ada' : dinas.datangPeserta}'),
          const SizedBox(height: 12),
          _buildDetailRow('PULANG',
              'Tag peserta : ${(dinas.pulangPeserta?.isEmpty ?? true) ? 'Tidak ada' : dinas.pulangPeserta}\nPejabat : ${(dinas.pejabat?.isEmpty ?? true) ? '-' : dinas.pejabat}\nJabatan : ${(dinas.jabatan?.isEmpty ?? true) ? '-' : dinas.jabatan}'),
          if (dinas.pulangJam != null)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _sedangHapus
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.redAccent),
                      )
                    : InkWell(
                        onTap: () => _konfirmasiHapusPulang(dinas),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.delete_outline_rounded,
                                size: 16, color: Colors.redAccent.shade200),
                            const SizedBox(width: 4),
                            Text('Hapus bukti Pulang',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.redAccent.shade200,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  // --- KARTU TIMELINE PENGINAPAN ---
  Widget _buildCardPenginapan(TimelinePenginapan inap, int index) {
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$index. ${inap.namaPenginapan}',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.black87)),
          const SizedBox(height: 4),
          Text(inap.alamat,
              style: TextStyle(
                  fontSize: 11, color: Colors.grey.shade400, height: 1.4)),
          const Divider(height: 32, color: Color(0xFFEEEEEE)),
          _buildDetailRow('WAKTU', inap.jam),
          const SizedBox(height: 12),
          _buildDetailRow('KAMAR', inap.ruangan),
        ],
      ),
    );
  }

  // --- KOMPONEN PELENGKAP UI ---
  Widget _buildTimePoint(String label, String? jam) {
    final hasData = jam != null;
    return Column(
      children: [
        Text(label,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
        const SizedBox(height: 4),
        Text(hasData ? jam : '--:--',
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Colors.black87)),
        const SizedBox(height: 4),
        Icon(Icons.camera_alt_outlined,
            size: 14,
            color: hasData ? Colors.grey.shade400 : Colors.transparent),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
            width: 65,
            child: Text(label,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade400))),
        Expanded(
            child: Text(value,
                style: TextStyle(
                    fontSize: 11, color: Colors.grey.shade600, height: 1.5))),
      ],
    );
  }

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 4.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          direction: Axis.horizontal,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(dashCount, (_) {
            return const SizedBox(
              width: dashWidth,
              height: 1.5,
              child: DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFFE0E0E0))),
            );
          }),
        );
      },
    );
  }
}