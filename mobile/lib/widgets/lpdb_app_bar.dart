import 'package:flutter/material.dart';

/// AppBar bersama berlogo LPDB, dengan gaya yang sama seperti di Beranda.
/// Pakai di tab Riwayat, Geotag, dan Bukti:
///
///   appBar: const LpdbAppBar(),
///   appBar: LpdbAppBar(actions: [IconButton(...)]),
class LpdbAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LpdbAppBar({super.key, this.actions});

  final List<Widget>? actions;

  static const Color navyBlue = Color(0xFF0D2A5C);

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Image.asset(
        'assets/images/logo_lpdb.png',
        height: 38,
        errorBuilder: (context, error, stackTrace) =>
        const Icon(Icons.business, color: Colors.white),
      ),
      centerTitle: false,
      backgroundColor: navyBlue,
      foregroundColor: Colors.white,
      elevation: 0,
      actions: actions,
    );
  }
}