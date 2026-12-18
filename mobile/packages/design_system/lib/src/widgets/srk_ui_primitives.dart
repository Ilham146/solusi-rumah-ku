import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Kartu permukaan datar berbingkai tipis sesuai prinsip PDF
/// (menghindari card bertumpuk & shadow tebal).
class SrkHairlineCard extends StatelessWidget {
  const SrkHairlineCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    this.borderColor = const Color(0xFFDCE6DF),
    this.radius = 20,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final card = Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: BorderSide(color: borderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(onTap: onTap, child: Padding(padding: padding, child: child))
          : Padding(padding: padding, child: child),
    );

    return onTap != null ? SrkPressScale(child: card) : card;
  }
}

/// Wadah inisial / kode layanan 2 huruf seperti EL, AP, AC, KP di PDF.
class SrkMonogramBadge extends StatelessWidget {
  const SrkMonogramBadge({
    super.key,
    required this.code,
    this.size = 44,
    this.backgroundColor = const Color(0xFFE7F0EA),
    this.foregroundColor = const Color(0xFF315B4F),
    this.isCircle = true,
  });

  final String code;
  final double size;
  final Color backgroundColor;
  final Color foregroundColor;
  final bool isCircle;

  @override
  Widget build(BuildContext context) {
    final display = code.trim().toUpperCase();
    final safeCode = display.length > 2 ? display.substring(0, 2) : display;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        safeCode,
        style: TextStyle(
          color: foregroundColor,
          fontSize: size * 0.33,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          height: 1,
        ),
      ),
    );
  }
}

/// Pill status (Terverifikasi, Menunggu, Online, SOS).
class SrkStatusPill extends StatelessWidget {
  const SrkStatusPill({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.leading,
  });

  factory SrkStatusPill.verified(String label) => SrkStatusPill(
        label: label,
        backgroundColor: const Color(0xFFE7F0EA),
        foregroundColor: const Color(0xFF315B4F),
        leading: const Icon(Icons.check_rounded, size: 14, color: Color(0xFF315B4F)),
      );

  factory SrkStatusPill.pending(String label) => SrkStatusPill(
        label: label,
        backgroundColor: const Color(0xFFFDF0E2),
        foregroundColor: const Color(0xFF9A5B1F),
      );

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Titik status hidup untuk indikator Online Mitra atau peringatan SOS.
class SrkLiveDot extends StatefulWidget {
  const SrkLiveDot({
    super.key,
    required this.active,
    this.activeColor = const Color(0xFF315B4F),
    this.inactiveColor = const Color(0xFF8C9B94),
    this.size = 8,
  });

  final bool active;
  final Color activeColor;
  final Color inactiveColor;
  final double size;

  @override
  State<SrkLiveDot> createState() => _SrkLiveDotState();
}

class _SrkLiveDotState extends State<SrkLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant SrkLiveDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final disable = MediaQuery.disableAnimationsOf(context);
    if (widget.active && !disable) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? widget.activeColor : widget.inactiveColor;
    final boxSize = widget.size * 2.2;

    return SizedBox(
      width: boxSize,
      height: boxSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.active)
            AnimatedBuilder(
              animation: _controller,
              builder: (_, __) {
                final v = _controller.value;
                return Transform.scale(
                  scale: 1.0 + v * 1.15,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color.withValues(alpha: (1 - v) * 0.35),
                    ),
                  ),
                );
              },
            ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ],
      ),
    );
  }
}

/// Efek tekan lembut tanpa merebut gesture dari InkWell/Button di dalamnya.
class SrkPressScale extends StatefulWidget {
  const SrkPressScale({super.key, required this.child, this.scale = 0.98});

  final Widget child;
  final double scale;

  @override
  State<SrkPressScale> createState() => _SrkPressScaleState();
}

class _SrkPressScaleState extends State<SrkPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disable = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) {
        if (!disable && !_pressed) setState(() => _pressed = true);
      },
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Animasi masuk bertahap (fade + slide ringan 14px) untuk seksi layar.
class SrkFadeSlideIn extends StatefulWidget {
  const SrkFadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 380),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  @override
  State<SrkFadeSlideIn> createState() => _SrkFadeSlideInState();
}

class _SrkFadeSlideInState extends State<SrkFadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  Timer? _timer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}