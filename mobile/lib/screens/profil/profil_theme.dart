// lib/screens/profil/profil_theme.dart
//
// Konstanta warna & helper transisi khusus modul Profil.
// Kalau project sudah punya file tema global (misal lib/theme/app_colors.dart),
// sebaiknya nilai di bawah ini disamakan / diimpor dari sana supaya tidak dobel.

import 'package:flutter/material.dart';
import 'package:animations/animations.dart';

class ProfilColors {
  static const Color navy = Color(0xFF0D2A5C);
  static const Color navyDark = Color(0xFF081A3D);
  static const Color skyBlue = Color(0xFF4A90D9);
  static const Color skyBlueLight = Color(0xFF8FC1E8);
  static const Color background = Color(0xFFF5F7FA);
  static const Color danger = Color(0xFFD64545);
  static const Color textMuted = Color(0xFF6B7280);

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, skyBlue],
  );
}

/// Navigasi dengan transisi Fade Through, konsisten dengan layar auth
/// (lihat OrbitingParticlesBackground & alur login/register/forgot password).
/// Mengembalikan Future<T?> supaya caller bisa `await` hasil balik
/// (misal: true kalau ada perubahan data, untuk trigger refresh).
Future<T?> navigateFade<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeThroughTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          child: child,
        );
      },
    ),
  );
}