import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkAmbientBackdrop,
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkMonogramBadge,
        SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _isRegister = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    final authRepo = ref.read(authRepositoryProvider);

    try {
      if (_isRegister) {
        final result = await authRepo.register(
          name: _nameCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          password: _passwordCtrl.text,
          passwordConfirmation: _confirmCtrl.text,
        );
        if (!mounted) return;
        context.push(
          '/otp',
          extra: {
            'phone': result.phone ?? _phoneCtrl.text.trim(),
            'purpose': 'phone_verification',
            'channel': result.channel,
          },
        );
      } else {
        final result = await authRepo.requestOtp(
          phone: _phoneCtrl.text.trim(),
          purpose: 'login',
        );
        if (!mounted) return;
        context.push(
          '/otp',
          extra: {
            'phone': result.phone ?? _phoneCtrl.text.trim(),
            'purpose': 'login',
            'channel': result.channel,
          },
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
            'Solusi Rumah Ku Mitra',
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
                      child: const _MitraAuthHero(
                        title: 'Portal Teknisi Makassar',
                        subtitle:
                            'Kelola profil, jadwal kerja, tawaran masuk, dan progres layanan dari satu aplikasi.',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 50),
                      child: SrkHairlineCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        color: AppColors.white.withValues(alpha: 0.96),
                        borderColor: AppColors.border,
                        radius: 22,
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _MitraModeToggle(
                                leftLabel: 'Masuk OTP',
                                rightLabel: 'Daftar Akun',
                                leftSelected: !_isRegister,
                                enabled: !_loading,
                                onSelectLeft: () => setState(() {
                                  _isRegister = false;
                                  _error = null;
                                }),
                                onSelectRight: () => setState(() {
                                  _isRegister = true;
                                  _error = null;
                                }),
                              ),
                              const SizedBox(height: AppSpacing.md + 4),
                              if (_isRegister) ...[
                                TextFormField(
                                  controller: _nameCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Nama Lengkap',
                                    fillColor: AppColors.canvas,
                                    prefixIcon: Icon(
                                      Icons.person_outline_rounded,
                                      color: AppColors.softSage,
                                    ),
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Wajib diisi'
                                          : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    fillColor: AppColors.canvas,
                                    prefixIcon: Icon(
                                      Icons.mail_outline_rounded,
                                      color: AppColors.softSage,
                                    ),
                                  ),
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                          ? 'Email tidak valid'
                                          : null,
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextFormField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                textInputAction: _isRegister
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                onFieldSubmitted:
                                    _isRegister ? null : (_) => _submit(),
                                decoration: const InputDecoration(
                                  labelText: 'Nomor WhatsApp (08xxxxxxxx)',
                                  fillColor: AppColors.canvas,
                                  prefixIcon: Icon(
                                    Icons.phone_outlined,
                                    color: AppColors.softSage,
                                  ),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().length < 9)
                                        ? 'Nomor tidak valid'
                                        : null,
                              ),
                              if (_isRegister) ...[
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _passwordCtrl,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    fillColor: AppColors.canvas,
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                      color: AppColors.softSage,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Tampilkan password'
                                          : 'Sembunyikan password',
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                  ),
                                  validator: (v) => (v == null || v.length < 8)
                                      ? 'Minimal 8 karakter'
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _confirmCtrl,
                                  obscureText: _obscureConfirm,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    labelText: 'Konfirmasi Password',
                                    fillColor: AppColors.canvas,
                                    prefixIcon: const Icon(
                                      Icons.verified_user_outlined,
                                      color: AppColors.softSage,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: _obscureConfirm
                                          ? 'Tampilkan password'
                                          : 'Sembunyikan password',
                                      onPressed: () => setState(
                                        () => _obscureConfirm =
                                            !_obscureConfirm,
                                      ),
                                      icon: Icon(
                                        _obscureConfirm
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                  ),
                                  validator: (v) => v != _passwordCtrl.text
                                      ? 'Password tidak sama'
                                      : null,
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerSoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.danger
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                  onPressed: _loading ? null : _submit,
                                  child: _loading
                                      ? const SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.white,
                                          ),
                                        )
                                      : Text(
                                          _isRegister
                                              ? 'Daftar & Kirim OTP'
                                              : 'Kirim OTP',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 95),
                      child: Text(
                        'Setelah masuk, lengkapi keahlian, lokasi kerja, dan jadwal ketersediaan untuk mulai menerima penawaran.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                          height: 1.4,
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

class _MitraAuthHero extends StatelessWidget {
  const _MitraAuthHero({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _MitraHeroRingsPainter()),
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
                      code: 'MT',
                      size: 44,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      foregroundColor: AppColors.white,
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.warmOrange,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'PORTAL MITRA',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: textTheme.headlineSmall?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.86),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MitraHeroRingsPainter extends CustomPainter {
  const _MitraHeroRingsPainter();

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

class _MitraModeToggle extends StatelessWidget {
  const _MitraModeToggle({
    required this.leftLabel,
    required this.rightLabel,
    required this.leftSelected,
    required this.enabled,
    required this.onSelectLeft,
    required this.onSelectRight,
  });

  final String leftLabel;
  final String rightLabel;
  final bool leftSelected;
  final bool enabled;
  final VoidCallback onSelectLeft;
  final VoidCallback onSelectRight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.sageSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Expanded(
            child: _MitraModeSegment(
              label: leftLabel,
              selected: leftSelected,
              enabled: enabled,
              onTap: onSelectLeft,
            ),
          ),
          Expanded(
            child: _MitraModeSegment(
              label: rightLabel,
              selected: !leftSelected,
              enabled: enabled,
              onTap: onSelectRight,
            ),
          ),
        ],
      ),
    );
  }
}

class _MitraModeSegment extends StatelessWidget {
  const _MitraModeSegment({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? AppColors.sage : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.white : AppColors.sageDark,
            ),
          ),
        ),
      ),
    );
  }
}
