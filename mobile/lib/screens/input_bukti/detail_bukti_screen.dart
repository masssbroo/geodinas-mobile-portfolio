// lib/screens/input_bukti/detail_bukti_screen.dart

import 'package:flutter/material.dart';
import '../profil/profil_theme.dart';
import '../../models/bukti_entry.dart';
import 'edit_bukti_screen.dart';

class DetailBuktiScreen extends StatefulWidget {
  final BuktiEntry bukti;

  const DetailBuktiScreen({super.key, required this.bukti});

  @override
  State<DetailBuktiScreen> createState() => _DetailBuktiScreenState();
}

class _DetailBuktiScreenState extends State<DetailBuktiScreen> {
  bool _adaPerubahan = false;

  Future<void> _bukaEdit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditBuktiScreen(bukti: widget.bukti),
      ),
    );
    if (changed == true) {
      _adaPerubahan = true;
      setState(() {});
    }
  }

  void _konfirmasiHapus() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Hapus Bukti'),
          content: Text(
            'Yakin ingin menghapus bukti untuk "${widget.bukti.namaKoperasi}"? '
                'Kunjungan ini akan kembali berstatus "Menunggu Bukti".',
          ),
          actionsPadding:
          const EdgeInsets.only(right: 16, bottom: 12, left: 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text('Batal',
                  style: TextStyle(color: ProfilColors.textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ProfilColors.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                // TODO: ganti dengan pemanggilan API hapus bukti ke backend.
                DummyBuktiData.hapusBukti(widget.bukti.id);
                Navigator.of(dialogContext).pop();
                Navigator.of(context).pop(true);
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bukti = widget.bukti;
    return Scaffold(
      backgroundColor: ProfilColors.background,
      appBar: AppBar(
        backgroundColor: ProfilColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Detail Bukti'),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(_adaPerubahan),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: _bukaEdit,
            tooltip: 'Edit Bukti',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _konfirmasiHapus,
            tooltip: 'Hapus Bukti',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: ProfilColors.headerGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    bukti.kategori,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  bukti.namaKoperasi,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  bukti.alamat,
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.access_time_rounded,
                        color: Colors.white.withOpacity(0.8), size: 14),
                    const SizedBox(width: 5),
                    Text(
                      _formatTanggalJam(bukti.waktuInput),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Catatan',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              bukti.catatan,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: ProfilColors.textMuted,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Foto Bukti (${bukti.fotoList.length})',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: bukti.fotoList.map((bytes) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  bytes,
                  width: 100,
                  height: 100,
                  fit: BoxFit.cover,
                ),
              );
            }).toList(),
          ),
        ],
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