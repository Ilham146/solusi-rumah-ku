import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkAmbientBackdrop,
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkMonogramBadge,
        SrkPressScale;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

class OtpVerifyScreen extends ConsumerStatefulWidget {
  const OtpVerifyScreen({
    super.key,
    required this.phone,
    required this.purpose,
    this.channel,
  });

  final String phone;
  final String purpose;
  final String? channel;

  @override
  ConsumerState<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends ConsumerState<OtpVerifyScreen> {
  final _codeCtrl = TextEditingController();
  Timer? _timer;

  int _cooldownSeconds = 60;
  bool _verifying = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldownSeconds = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds -= 1);
      }
    });
  }

  Future<void> _verify() async {
    final code = _codeCtrl.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'Masukkan kode OTP yang lengkap.');
      return;
    }

    final platform =
        Theme.of(context).platform == TargetPlatform.iOS ? 'ios' : 'android';

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      await ref.read(authRepositoryProvider).verifyOtp(
            phone: widget.phone,
            purpose: widget.purpose,
            code: code,
            appTarget: 'mitra',
            platform: platform,
          );
      ref.invalidate(authUserProvider);
      ref.invalidate(mitraProfileProvider);
      ref.invalidate(mitraOffersProvider);
      ref.invalidate(mitraBookingsProvider);
      if (!mounted) return;
      context.go('/home');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_cooldownSeconds > 0 || _resending) return;

    setState(() {
      _resending = true;
      _error = null;
    });

    try {
      await ref.read(authRepositoryProvider).requestOtp(
            phone: widget.phone,
            purpose: widget.purpose,
          );
      if (!mounted) return;
      showMitraSnackBar(context, 'Kode OTP baru telah dikirim.');
      _startCooldown();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final channelText =
        (widget.channel != null && widget.channel!.isNotEmpty)
            ? ' via ${widget.channel}'
            : '';

    return SrkAmbientBackdrop(
      baseColor: AppColors.canvas,
      paleSageColor: AppColors.sageSoft,
      softSageColor: AppColors.softSage,
      forestColor: AppColors.sage,
      warmOrangeColor: AppColors.warmOrange,
      showBlueprintLines: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text(
            'Verifikasi OTP',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SrkFadeSlideIn(
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.sage,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            const Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _MitraOtpRingsPainter(),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      SrkMonogramBadge(
                                        code: 'OT',
                                        size: 44,
                                        backgroundColor:
                                            Colors.white.withValues(alpha: 0.16),
                                        foregroundColor: AppColors.white,
                                      ),
                                      const SizedBox(width: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          widget.phone,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: AppColors.white,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Masukkan Kode OTP',
                                    style: textTheme.headlineSmall?.copyWith(
                                      color: AppColors.white,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Kami telah mengirim kode verifikasi$channelText ke ${widget.phone}. Sesi ini akan membuka akses aplikasi Mitra.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.86),
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 50),
                      child: SrkHairlineCard(
                        padding: const EdgeInsets.all(AppSpacing.md + 4),
                        color: AppColors.white.withValues(alpha: 0.96),
                        borderColor: AppColors.border,
                        radius: 22,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Kode OTP',
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _codeCtrl,
                              enabled: !_verifying,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              textAlign: TextAlign.center,
                              autofillHints: const [
                                AutofillHints.oneTimeCode,
                              ],
                              style: textTheme.headlineSmall?.copyWith(
                                letterSpacing: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.sageDark,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6),
                              ],
                              decoration: const InputDecoration(
                                fillColor: AppColors.canvas,
                                hintText:
                                    '\u2022\u2022\u2022\u2022\u2022\u2022',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 16,
                                ),
                              ),
                              onSubmitted: (_) => _verify(),
                            ),
                            const SizedBox(height: 12),
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _codeCtrl,
                              builder: (context, value, _) {
                                final length = value.text.trim().length;
                                return _MitraOtpProgressBar(
                                  filledCount: length,
                                );
                              },
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.dangerSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color:
                                        AppColors.danger.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      size: 18,
                                      color: AppColors.danger,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _error!,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.dangerDark,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                            SrkPressScale(
                              child: FilledButton(
                                onPressed: _verifying ? null : _verify,
                                child: _verifying
                                    ? const SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Verifikasi & Masuk',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextButton(
                              onPressed: (_cooldownSeconds > 0 || _resending)
                                  ? null
                                  : _resend,
                              child: Text(
                                _cooldownSeconds > 0
                                    ? 'Kirim ulang OTP (${_cooldownSeconds}d)'
                                    : 'Kirim Ulang OTP',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: (_cooldownSeconds > 0 || _resending)
                                      ? AppColors.inkMuted
                                      : AppColors.sageDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MitraOtpRingsPainter extends CustomPainter {
  const _MitraOtpRingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.25),
      size.shortestSide * 0.46,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.25),
      size.shortestSide * 0.72,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.09)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MitraOtpProgressBar extends StatelessWidget {
  const _MitraOtpProgressBar({required this.filledCount});

  final int filledCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 6; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 4,
              decoration: BoxDecoration(
                color: i < filledCount ? AppColors.sage : AppColors.sageSoft,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
