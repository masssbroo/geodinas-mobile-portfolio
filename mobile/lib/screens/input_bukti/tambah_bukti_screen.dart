// lib/screens/input_bukti/tambah_bukti_screen.dart

import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../profil/profil_theme.dart';
import '../../models/geotag_entry.dart';
import '../../models/bukti_entry.dart';

class TambahBuktiScreen extends StatefulWidget {
  final GeotagEntry geotag;

  const TambahBuktiScreen({super.key, required this.geotag});

  @override
  State<TambahBuktiScreen> createState() => _TambahBuktiScreenState();
}

class _TambahBuktiScreenState extends State<TambahBuktiScreen> {
  final _formKey = GlobalKey<FormState>();
  final _catatanController = TextEditingController();

  String _kategoriTerpilih = kategoriBuktiOptions.first;
  final List<Uint8List> _fotoList = [];
  bool _isSaving = false;

  @override
  void dispose() {
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _tambahFoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1000,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      setState(() => _fotoList.add(bytes));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: ProfilColors.danger,
        ),
      );
    }
  }

  void _pilihSumberFoto() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: ProfilColors.navy),
                title: Text(
                  kIsWeb ? 'Pilih File dari Perangkat' : 'Pilih dari Galeri',
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _tambahFoto(ImageSource.gallery);
                },
              ),
              if (!kIsWeb)
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined,
                      color: ProfilColors.navy),
                  title: const Text('Ambil Foto dengan Kamera'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _tambahFoto(ImageSource.camera);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submitBukti() async {
    if (!_formKey.currentState!.validate()) return;
    if (_fotoList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tambahkan minimal 1 foto sebagai bukti'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: ProfilColors.danger,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    // TODO: ganti dengan pemanggilan API submit bukti ke backend,
    // termasuk upload seluruh isi `_fotoList`.
    await Future.delayed(const Duration(milliseconds: 800));

    final bukti = BuktiEntry(
      id: 'BKT-${DateTime.now().millisecondsSinceEpoch}',
      geotagId: widget.geotag.id,
      namaKoperasi: widget.geotag.namaKoperasi,
      alamat: widget.geotag.alamat,
      latitude: widget.geotag.latitude,
      longitude: widget.geotag.longitude,
      kategori: _kategoriTerpilih,
      catatan: _catatanController.text.trim(),
      fotoList: _fotoList,
      waktuInput: DateTime.now(),
    );

    DummyBuktiData.tambahBukti(bukti);

    if (!mounted) return;
    setState(() => _isSaving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bukti berhasil disimpan'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: ProfilColors.navy,
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProfilColors.background,
      appBar: AppBar(
        backgroundColor: ProfilColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Input Bukti'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildKunjunganCard(),
              const SizedBox(height: 22),
              _buildLabel('Kategori Bukti'),
              DropdownButtonFormField<String>(
                initialValue: _kategoriTerpilih,
                decoration: _inputDecoration(),
                items: kategoriBuktiOptions
                    .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _kategoriTerpilih = value);
                  }
                },
              ),
              const SizedBox(height: 18),
              _buildLabel('Catatan'),
              TextFormField(
                controller: _catatanController,
                maxLines: 4,
                decoration: _inputDecoration(
                  hint: 'Tuliskan catatan hasil kunjungan...',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Catatan tidak boleh kosong';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              _buildLabel('Foto Bukti'),
              _buildFotoGrid(),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ProfilColors.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _isSaving ? null : _submitBukti,
                  child: _isSaving
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.4,
                    ),
                  )
                      : const Text(
                    'Simpan Bukti',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKunjunganCard() {
    final g = widget.geotag;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: ProfilColors.headerGradient,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_rounded,
                  color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text(
                'Data dari Geotag · ${g.id}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            g.namaKoperasi,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            g.alamat,
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.my_location_rounded,
                  color: Colors.white.withOpacity(0.8), size: 14),
              const SizedBox(width: 5),
              Text(
                g.koordinatText,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.85),
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(width: 14),
              Icon(Icons.access_time_rounded,
                  color: Colors.white.withOpacity(0.8), size: 14),
              const SizedBox(width: 5),
              Text(
                _formatTanggalJam(g.waktuKunjungan),
                style: TextStyle(
                  color: Colors.white.withOpacity(0.85),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFotoGrid() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ..._fotoList.asMap().entries.map((entry) {
          final index = entry.key;
          final bytes = entry.value;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  bytes,
                  width: 92,
                  height: 92,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                right: -6,
                top: -6,
                child: GestureDetector(
                  onTap: () => setState(() => _fotoList.removeAt(index)),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: ProfilColors.danger,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close_rounded,
                        color: Colors.white, size: 14),
                  ),
                ),
              ),
            ],
          );
        }),
        GestureDetector(
          onTap: _pilihSumberFoto,
          child: Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: ProfilColors.navy.withOpacity(0.3),
                style: BorderStyle.solid,
              ),
            ),
            alignment: Alignment.center,
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_a_photo_outlined,
                    color: ProfilColors.navy, size: 22),
                SizedBox(height: 4),
                Text(
                  'Tambah',
                  style: TextStyle(fontSize: 10.5, color: ProfilColors.navy),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF374151),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ProfilColors.navy, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ProfilColors.danger),
      ),
    );
  }

  String _formatTanggalJam(DateTime dt) {
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final jam = dt.hour.toString().padLeft(2, '0');
    final menit = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${bulan[dt.month - 1]} ${dt.year}, $jam:$menit';
  }
}