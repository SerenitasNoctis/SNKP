import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A calm aurora: dark sky, soft curtains of light, and a few stars. A
/// [RepaintBoundary] in the scaffold caches it, so it costs nothing while the
/// content above it repaints.
class TvAuroraBackground extends StatelessWidget {
  const TvAuroraBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      painter: _AuroraPainter(),
      isComplex: true,
      willChange: false,
    );
  }
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter();

  static const _curtains = [
    (0.08, 0.48, 0.20, Color(0xFF3AFFA0), 0.28),
    (0.38, 0.38, 0.44, Color(0xFF4AE3FF), 0.20),
    (0.62, 0.32, 0.76, Color(0xFF7B5BFF), 0.24),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF080B1E),
          Color(0xFF0C1230),
          Color(0xFF0E1129),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    for (final (start, width, curve, color, opacity) in _curtains) {
      _drawCurtain(canvas, size, start, width, curve, color, opacity);
    }

    _drawStars(canvas, size);
  }

  void _drawCurtain(
    Canvas canvas,
    Size size,
    double start,
    double width,
    double curve,
    Color color,
    double opacity,
  ) {
    final left = start * size.width;
    final right = (start + width) * size.width;
    final path = Path()
      ..moveTo(left, 0)
      ..cubicTo(
        left + curve * size.width,
        size.height * 0.30,
        right - curve * size.width,
        size.height * 0.62,
        right,
        size.height,
      );
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * size.width * 0.9
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16)
      ..color = color.withValues(alpha: opacity);
    canvas.drawPath(path, glow);
    final core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * size.width * 0.24
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: opacity * 1.6);
    canvas.drawPath(path, core);
  }

  void _drawStars(Canvas canvas, Size size) {
    final rng = math.Random(7);
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    for (var i = 0; i < 70; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height * 0.68;
      final radius = 0.4 + rng.nextDouble() * 1.3;
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) => false;
}
