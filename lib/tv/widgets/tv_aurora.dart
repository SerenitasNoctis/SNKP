import 'dart:math' as math;

import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// Ambient backdrop that adapts cleanly to both dark and light TV themes.
/// Wrapped in a [RepaintBoundary] by [TvScaffold] so focus moves never repaint it.
class TvAuroraBackground extends StatelessWidget {
  const TvAuroraBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final base = SurfaceLevel.page.colorOf(colorScheme);
    return CustomPaint(
      painter: _AuroraPainter(
        base: base,
        primary: colorScheme.primary,
        success: colorScheme.success,
        isDark: isDark,
      ),
      isComplex: true,
      willChange: false,
    );
  }
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter({
    required this.base,
    required this.primary,
    required this.success,
    required this.isDark,
  });

  final Color base;
  final Color primary;
  final Color success;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final skyTop = isDark
        ? Color.alphaBlend(primary.withValues(alpha: 0.08), base)
        : Color.alphaBlend(primary.withValues(alpha: 0.05), base);
    final sky = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [skyTop, base],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    final curtains = [
      (0.06, 0.42, 0.18, primary, isDark ? 0.14 : 0.08),
      (0.45, 0.36, 0.52, success, isDark ? 0.11 : 0.06),
      (0.68, 0.28, 0.78, primary, isDark ? 0.10 : 0.05),
    ];
    for (final (start, width, curve, color, opacity) in curtains) {
      _drawCurtain(canvas, size, start, width, curve, color, opacity);
    }

    if (isDark) {
      _drawStars(canvas, size);
    }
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
    final rect = Rect.fromLTRB(
      math.min(left, right) - width * size.width * 0.4,
      0,
      math.max(left, right) + width * size.width * 0.4,
      size.height,
    );
    final path = Path()
      ..moveTo(left, 0)
      ..cubicTo(
        left + curve * size.width,
        size.height * 0.28,
        right - curve * size.width,
        size.height * 0.64,
        right,
        size.height,
      );
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * size.width * 0.75
      ..strokeCap = StrokeCap.round
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: opacity),
          color.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawPath(path, glow);
  }

  void _drawStars(Canvas canvas, Size size) {
    final rng = math.Random(7);
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.25);
    for (var i = 0; i < 48; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height * 0.65;
      final radius = 0.5 + rng.nextDouble() * 1.1;
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) =>
      oldDelegate.base != base ||
      oldDelegate.primary != primary ||
      oldDelegate.success != success ||
      oldDelegate.isDark != isDark;
}
