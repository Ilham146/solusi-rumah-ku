import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Background animatif tenang untuk Customer & Mitra:
/// warm white + 3 sapuan tonal sage/orange yang bergerak lambat
/// + garis kontur arsitektural tipis. Tanpa efek neon/glow berat.
class SrkAmbientBackdrop extends StatefulWidget {
  const SrkAmbientBackdrop({
    super.key,
    required this.child,
    this.baseColor = const Color(0xFFF8FAF7),
    this.paleSageColor = const Color(0xFFE7F0EA),
    this.softSageColor = const Color(0xFF6F9B89),
    this.forestColor = const Color(0xFF315B4F),
    this.warmOrangeColor = const Color(0xFFE6A15A),
    this.showBlueprintLines = true,
    this.cycleDuration = const Duration(seconds: 22),
    this.intensity = 1.0,
  });

  final Widget child;
  final Color baseColor;
  final Color paleSageColor;
  final Color softSageColor;
  final Color forestColor;
  final Color warmOrangeColor;
  final bool showBlueprintLines;
  final Duration cycleDuration;
  final double intensity;

  @override
  State<SrkAmbientBackdrop> createState() => _SrkAmbientBackdropState();
}

class _SrkAmbientBackdropState extends State<SrkAmbientBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.cycleDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.disableAnimationsOf(context);
    if (disable != _reduceMotion) {
      _reduceMotion = disable;
      if (_reduceMotion) {
        _controller.stop();
        _controller.value = 0.25;
      } else {
        _controller.repeat();
      }
    } else if (!_reduceMotion && !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.baseColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _SrkAmbientPainter(
                      progress: _controller.value,
                      paleSageColor: widget.paleSageColor,
                      softSageColor: widget.softSageColor,
                      forestColor: widget.forestColor,
                      warmOrangeColor: widget.warmOrangeColor,
                      showBlueprintLines: widget.showBlueprintLines,
                      intensity: widget.intensity.clamp(0.0, 1.5),
                    ),
                    size: Size.infinite,
                  );
                },
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _SrkAmbientPainter extends CustomPainter {
  const _SrkAmbientPainter({
    required this.progress,
    required this.paleSageColor,
    required this.softSageColor,
    required this.forestColor,
    required this.warmOrangeColor,
    required this.showBlueprintLines,
    required this.intensity,
  });

  final double progress;
  final Color paleSageColor;
  final Color softSageColor;
  final Color forestColor;
  final Color warmOrangeColor;
  final bool showBlueprintLines;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 2 * math.pi;
    final shortest = size.shortestSide;

    // 1. Sapuan pale sage lembut di area atas-kanan
    final topRightCenter = Offset(
      size.width * (0.86 + 0.09 * math.sin(t)),
      size.height * (0.09 + 0.04 * math.cos(t * 0.9)),
    );
    _paintWash(
      canvas,
      topRightCenter,
      shortest * 0.92,
      paleSageColor.withValues(alpha: 0.72 * intensity),
      paleSageColor.withValues(alpha: 0.0),
    );

    // 2. Aksen soft sage sangat tenang di kiri-tengah
    final midLeftCenter = Offset(
      size.width * (0.06 + 0.08 * math.cos(t * 0.8 + 0.8)),
      size.height * (0.44 + 0.05 * math.sin(t * 0.7 + 0.4)),
    );
    _paintWash(
      canvas,
      midLeftCenter,
      shortest * 0.78,
      softSageColor.withValues(alpha: 0.10 * intensity),
      softSageColor.withValues(alpha: 0.0),
    );

    // 3. Sentuhan warm orange tipis sebagai penyeimbang suhu ruang
    final bottomAccentCenter = Offset(
      size.width * (0.88 + 0.07 * math.sin(t * 0.6 + 2.1)),
      size.height * (0.86 + 0.04 * math.cos(t + 1.2)),
    );
    _paintWash(
      canvas,
      bottomAccentCenter,
      shortest * 0.68,
      warmOrangeColor.withValues(alpha: 0.075 * intensity),
      warmOrangeColor.withValues(alpha: 0.0),
    );

    // 4. Garis kontur arsitektural tipis (selaras dengan motif kurva rute)
    if (showBlueprintLines) {
      final driftY = 10.0 * math.sin(t);
      final linePaint = Paint()
        ..color = forestColor.withValues(alpha: 0.045 * intensity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      final upperCurve = Path()
        ..moveTo(-20, size.height * 0.18 + driftY)
        ..cubicTo(
          size.width * 0.30,
          size.height * 0.11 - driftY,
          size.width * 0.66,
          size.height * 0.26 + driftY * 0.6,
          size.width + 20,
          size.height * 0.15 - driftY * 0.5,
        );
      canvas.drawPath(upperCurve, linePaint);

      final lowerCurve = Path()
        ..moveTo(-20, size.height * 0.80 - driftY * 0.7)
        ..cubicTo(
          size.width * 0.34,
          size.height * 0.73 + driftY,
          size.width * 0.72,
          size.height * 0.89 - driftY * 0.6,
          size.width + 20,
          size.height * 0.78 + driftY * 0.5,
        );
      canvas.drawPath(lowerCurve, linePaint);

      final arcPaint = Paint()
        ..color = softSageColor.withValues(alpha: 0.055 * intensity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(
        Offset(size.width * 0.94, size.height * 0.08 + driftY * 0.4),
        shortest * 0.36,
        arcPaint,
      );
    }
  }

  void _paintWash(
    Canvas canvas,
    Offset center,
    double radius,
    Color innerColor,
    Color outerColor,
  ) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [innerColor, outerColor],
      ).createShader(rect);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _SrkAmbientPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.paleSageColor != paleSageColor ||
        oldDelegate.softSageColor != softSageColor ||
        oldDelegate.forestColor != forestColor ||
        oldDelegate.warmOrangeColor != warmOrangeColor ||
        oldDelegate.showBlueprintLines != showBlueprintLines ||
        oldDelegate.intensity != intensity;
  }
}