import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Background interaktif dengan titik-titik (dot) yang mengambang/orbit
/// terus-menerus, dan menjauh saat didekati kursor (web/desktop) atau
/// disentuh/di-drag (mobile).
///
/// Pakai widget ini sebagai pembungkus di [Scaffold.body] pada halaman
/// Login, Daftar Akun, dan Lupa Password:
///
/// ```dart
/// body: OrbitingParticlesBackground(
///   child: SafeArea( ...konten form seperti biasa... ),
/// ),
/// ```
class OrbitingParticlesBackground extends StatefulWidget {
  final Widget child;
  final int particleCount;
  final Color particleColor;
  final List<Color> gradientColors;

  const OrbitingParticlesBackground({
    super.key,
    required this.child,
    this.particleCount = 250,
    this.particleColor = const Color(0xFF0D2A5C),
    this.gradientColors = const [Color(0xFFBFE3EF), Color(0xFFD9EEF3)],
  });

  @override
  State<OrbitingParticlesBackground> createState() =>
      _OrbitingParticlesBackgroundState();
}

class _OrbitingParticlesBackgroundState
    extends State<OrbitingParticlesBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<_Particle> _particles = [];
  Offset? _pointerPosition;
  Size _lastSize = Size.zero;
  Duration _lastElapsed = Duration.zero;

  static const double _repelRadius = 90;
  static const double _repelStrength = 1400;
  static const double _damping = 6; // makin besar makin cepat balik ke jalur orbit

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _initParticles(Size size) {
    if (_particles.isNotEmpty) return;
    final rnd = Random();
    for (int i = 0; i < widget.particleCount; i++) {
      final centerX = rnd.nextDouble() * size.width;
      final centerY = rnd.nextDouble() * size.height;
      _particles.add(
        _Particle(
          orbitCenter: Offset(centerX, centerY),
          orbitRadius: 14 + rnd.nextDouble() * 46,
          angle: rnd.nextDouble() * 2 * pi,
          angularSpeed: (rnd.nextBool() ? 1 : -1) * (0.15 + rnd.nextDouble() * 0.35),
          radius: 1.6 + rnd.nextDouble() * 2.6,
          opacity: 0.18 + rnd.nextDouble() * 0.3,
        ),
      );
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (_lastElapsed == Duration.zero)
        ? 0.0
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (dt <= 0 || dt > 0.1 || _particles.isEmpty) {
      if (mounted) setState(() {});
      return;
    }

    for (final p in _particles) {
      // Orbit terus berjalan, tidak pernah berhenti.
      p.angle += p.angularSpeed * dt;
      final basePos = p.orbitCenter +
          Offset(cos(p.angle), sin(p.angle)) * p.orbitRadius;

      // Cek jarak ke pointer (kursor/sentuhan), lalu tolak menjauh.
      if (_pointerPosition != null) {
        final currentPos = basePos + p.displacement;
        final diff = currentPos - _pointerPosition!;
        final dist = diff.distance;
        if (dist < _repelRadius && dist > 0.01) {
          final force = (1 - dist / _repelRadius) * _repelStrength;
          final dir = diff / dist;
          p.displacement += dir * force * dt;
        }
      }

      // Displacement meluruh pelan-pelan, jadi partikel selalu
      // kembali mulus ke jalur orbitnya.
      p.displacement -= p.displacement * (_damping * dt).clamp(0, 1);

      p.currentPos = basePos + p.displacement;
    }

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _updatePointer(Offset position) {
    _pointerPosition = position;
  }

  void _clearPointer() {
    _pointerPosition = null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        if (size != _lastSize && size.width > 0 && size.height > 0) {
          _lastSize = size;
          _particles.clear();
          _initParticles(size);
        }

        return Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: widget.gradientColors,
            ),
          ),
          child: MouseRegion(
            onHover: (event) => _updatePointer(event.localPosition),
            onExit: (_) => _clearPointer(),
            child: Listener(
              onPointerDown: (event) => _updatePointer(event.localPosition),
              onPointerMove: (event) => _updatePointer(event.localPosition),
              onPointerUp: (_) => _clearPointer(),
              onPointerCancel: (_) => _clearPointer(),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ParticlePainter(
                          particles: _particles,
                          color: widget.particleColor,
                        ),
                      ),
                    ),
                  ),
                  widget.child,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Particle {
  Offset orbitCenter;
  double orbitRadius;
  double angle;
  double angularSpeed;
  double radius;
  double opacity;
  Offset displacement;
  Offset currentPos;

  _Particle({
    required this.orbitCenter,
    required this.orbitRadius,
    required this.angle,
    required this.angularSpeed,
    required this.radius,
    required this.opacity,
  })  : displacement = Offset.zero,
        currentPos = orbitCenter;
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final Color color;

  _ParticlePainter({required this.particles, required this.color});

  static const double _lineDistance = 100;

  @override
  void paint(Canvas canvas, Size size) {
    // Garis tipis penghubung antar dot yang berdekatan (efek constellation).
    final linePaint = Paint()
      ..color = color.withOpacity(0.06)
      ..strokeWidth = 1;

    for (int i = 0; i < particles.length; i++) {
      for (int j = i + 1; j < particles.length; j++) {
        final d = (particles[i].currentPos - particles[j].currentPos).distance;
        if (d < _lineDistance) {
          canvas.drawLine(
            particles[i].currentPos,
            particles[j].currentPos,
            linePaint,
          );
        }
      }
    }

    // Titik-titiknya sendiri.
    for (final p in particles) {
      final dotPaint = Paint()..color = color.withOpacity(p.opacity);
      canvas.drawCircle(p.currentPos, p.radius, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) => true;
}