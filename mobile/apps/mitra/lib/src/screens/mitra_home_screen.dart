import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkLiveDot,
        SrkMonogramBadge,
        SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

class MitraHomeScreen extends ConsumerStatefulWidget {
  const MitraHomeScreen({super.key});

  @override
  ConsumerState<MitraHomeScreen> createState() => _MitraHomeScreenState();
}

class _MitraHomeScreenState extends ConsumerState<MitraHomeScreen> {
  bool _updating = false;

  Future<void> _refresh() async {
    ref.invalidate(authUserProvider);
    ref.invalidate(mitraProfileProvider);
    try {
      await ref.read(mitraProfileProvider.future);
    } catch (_) {
      // State error ditangani oleh provider saat rebuild.
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Keluar dari Aplikasi?'),
        content: const Text(
          'Sesi perangkat ini akan diakhiri. Anda perlu verifikasi OTP lagi saat masuk.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await ref.read(authRepositoryProvider).logout();
    ref.invalidate(authUserProvider);
    ref.invalidate(mitraProfileProvider);
    ref.invalidate(mitraOffersProvider);
    ref.invalidate(mitraBookingsProvider);
    if (!mounted) return;
    context.go('/auth');
  }

  Future<void> _updateToggle({bool? isOnline, bool? acceptsSos}) async {
    if (_updating) return;
    setState(() => _updating = true);
    try {
      await ref.read(mitraRepositoryProvider).updateProfile(
            isOnline: isOnline,
            acceptsSos: acceptsSos,
          );
      ref.invalidate(mitraProfileProvider);
      if (!mounted) return;
      if (isOnline != null) {
        showMitraSnackBar(
          context,
          isOnline
              ? 'Status berubah menjadi Online.'
              : 'Status berubah menjadi Offline.',
        );
      } else if (acceptsSos != null) {
        showMitraSnackBar(
          context,
          acceptsSos
              ? 'Siap menerima panggilan darurat SOS.'
              : 'Panggilan darurat SOS dinonaktifkan.',
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  void _onOnlinePillTap(MitraProfileModel profile) {
    if (_updating) return;
    if (!profile.isVerified && !profile.isOnline) {
      showMitraSnackBar(
        context,
        'Status Online aktif setelah profil diverifikasi admin.',
      );
      return;
    }
    _updateToggle(isOnline: !profile.isOnline);
  }

  Future<void> _openEditProfile(MitraProfileModel profile) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditProfileSheet(profile: profile),
    );
    if (saved == true && mounted) {
      ref.invalidate(mitraProfileProvider);
      showMitraSnackBar(context, 'Profil mitra berhasil diperbarui.');
    }
  }

  Future<void> _openUpdateLocation(MitraLocationModel? location) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LocationUpdateSheet(initialLocation: location),
    );
    if (saved == true && mounted) {
      ref.invalidate(mitraProfileProvider);
      showMitraSnackBar(context, 'Lokasi kerja berhasil diperbarui.');
    }
  }

  String _greetingName(MitraProfileModel? profile, AuthUser? user) {
    final raw = (user?.name.trim().isNotEmpty == true)
        ? user!.name.trim()
        : (profile?.businessName?.trim().isNotEmpty == true
            ? profile!.businessName!.trim()
            : 'Mitra');
    final first = raw.split(RegExp(r'\s+')).first;
    return first.isEmpty ? 'Mitra' : first;
  }

  String _initialsFrom(String raw) {
    final parts = raw
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'MT';
    if (parts.length == 1) {
      return parts.first.length >= 2
          ? parts.first.substring(0, 2).toUpperCase()
          : parts.first.toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(mitraProfileProvider);
    final authUserAsync = ref.watch(authUserProvider);
    final user = switch (authUserAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: _refresh,
          child: switch (profileAsync) {
            AsyncLoading() => _buildLoadingState(user),
            AsyncError(:final error) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                children: [
                  _buildTopBar(context, null, user),
                  const SizedBox(height: AppSpacing.lg),
                  MitraErrorRetryCard(
                    message: error is ApiException
                        ? error.message
                        : 'Gagal memuat profil mitra.',
                    onRetry: _refresh,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: _confirmLogout,
                    child: const Text('Masuk Ulang dengan OTP'),
                  ),
                ],
              ),
            AsyncData(:final value) => value == null
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ),
                    children: [
                      _buildTopBar(context, null, user),
                      const SizedBox(height: AppSpacing.lg),
                      _MitraOnboardingView(user: user),
                    ],
                  )
                : _buildDashboard(context, value, user),
          },
        ),
      ),
    );
  }

  Widget _buildLoadingState(AuthUser? user) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _buildTopBar(context, null, user),
        const SizedBox(height: 96),
        const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color: AppColors.sage,
                strokeWidth: 2.5,
              ),
              SizedBox(height: AppSpacing.md),
              Text(
                'Memuat beranda mitra...',
                style: TextStyle(color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    MitraProfileModel? profile,
    AuthUser? user,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final online = profile?.isOnline ?? false;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selamat datang,',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _greetingName(profile, user),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (profile != null) ...[
          SrkPressScale(
            child: Material(
              color: online
                  ? AppColors.sageSoft.withValues(alpha: 0.96)
                  : AppColors.white.withValues(alpha: 0.92),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: BorderSide(
                  color: online
                      ? AppColors.softSage.withValues(alpha: 0.45)
                      : AppColors.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _onOnlinePillTap(profile),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SrkLiveDot(
                        active: online,
                        activeColor: AppColors.sage,
                        inactiveColor: const Color(0xFF8C9B94),
                        size: 7,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        online ? 'Online' : 'Offline',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: online ? AppColors.sageDark : AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        _HeaderIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Muat ulang',
          onPressed: _refresh,
        ),
        const SizedBox(width: 6),
        _HeaderIconButton(
          icon: Icons.logout_rounded,
          tooltip: 'Keluar',
          onPressed: _confirmLogout,
        ),
      ],
    );
  }

  Widget _buildDashboard(
    BuildContext context,
    MitraProfileModel profile,
    AuthUser? user,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final activeSlotsCount =
        profile.availabilities.where((slot) => slot.isActive).length;
    final radiusKm = (profile.serviceRadiusM / 1000).round();
    final location = profile.location;
    final displayTitle = profile.businessName?.isNotEmpty == true
        ? profile.businessName!
        : (user?.name ?? 'Mitra Solusi Rumah Ku');

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      children: [
        SrkFadeSlideIn(
          child: _buildTopBar(context, profile, user),
        ),
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 50),
          child: _MitraHeroCard(
            initials: _initialsFrom(displayTitle),
            title: displayTitle,
            subtitle: user != null
                ? '${user.name} \u2022 ${user.phone}'
                : 'Wilayah ${profile.regionCode}',
            regionCode: profile.regionCode,
            bio: profile.bio,
            verificationStatus: profile.verificationStatus,
            onViewOffers: () => context.go('/offers'),
            onEditProfile: () => _openEditProfile(profile),
          ),
        ),
        if (profile.verificationNotes?.isNotEmpty == true) ...[
          const SizedBox(height: AppSpacing.md),
          SrkFadeSlideIn(
            delay: const Duration(milliseconds: 90),
            child: _NoticeBanner(
              backgroundColor: AppColors.orangeSoft,
              borderColor: AppColors.warmOrange.withValues(alpha: 0.45),
              icon: Icons.info_outline_rounded,
              iconColor: AppColors.orange,
              textColor: AppColors.orangeDark,
              message: 'Catatan admin: ${profile.verificationNotes!}',
            ),
          ),
        ],
        if (!profile.isVerified) ...[
          const SizedBox(height: AppSpacing.md),
          SrkFadeSlideIn(
            delay: const Duration(milliseconds: 110),
            child: _NoticeBanner(
              backgroundColor: AppColors.sageSoft,
              borderColor: AppColors.softSage.withValues(alpha: 0.35),
              icon: Icons.verified_user_outlined,
              iconColor: AppColors.sage,
              textColor: AppColors.sageDark,
              message:
                  'Status Online aktif setelah profil diverifikasi admin. Sambil menunggu, lengkapi keahlian, jadwal, dan lokasi Anda.',
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 130),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MitraSectionHeader(
                title: 'Ringkasan',
                subtitle: 'Data profil terverifikasi dari akun Anda.',
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'Rating',
                      value: profile.ratingAvg != null
                          ? profile.ratingAvg!.toStringAsFixed(1)
                          : '\u2014',
                      accentIcon: profile.ratingAvg != null
                          ? const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: AppColors.warmOrange,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _MetricTile(
                      label: 'Selesai',
                      value: '${profile.completedJobsCount}',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _MetricTile(
                      label: 'Jangkauan',
                      value: '$radiusKm km',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MitraSectionHeader(title: 'Status Operasional'),
              const SizedBox(height: AppSpacing.sm),
              SrkHairlineCard(
                padding: EdgeInsets.zero,
                borderColor: AppColors.border,
                radius: 20,
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: SrkLiveDot(
                        active: profile.isOnline,
                        activeColor: AppColors.sage,
                        inactiveColor: const Color(0xFF8C9B94),
                        size: 8,
                      ),
                      value: profile.isOnline,
                      onChanged: (!_updating &&
                              (profile.isVerified || profile.isOnline))
                          ? (val) => _updateToggle(isOnline: val)
                          : null,
                      title: const Text(
                        'Status Online',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      subtitle: Text(
                        profile.isVerified
                            ? (profile.isOnline
                                ? 'Menerima penawaran di area ${profile.regionCode}'
                                : 'Sedang tidak menerima penawaran baru')
                            : 'Tersedia setelah profil terverifikasi',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                    SwitchListTile(
                      secondary: SrkLiveDot(
                        active: profile.acceptsSos,
                        activeColor: AppColors.warmOrange,
                        inactiveColor: const Color(0xFF8C9B94),
                        size: 8,
                      ),
                      value: profile.acceptsSos,
                      onChanged: _updating
                          ? null
                          : (val) => _updateToggle(acceptsSos: val),
                      title: const Text(
                        'Terima Panggilan SOS',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      subtitle: Text(
                        'Permintaan darurat rumah di area layanan',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 220),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MitraSectionHeader(
                title: 'Akses Cepat',
                subtitle: 'Kelola permintaan dan kesiapan layanan.',
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.notifications_active_outlined,
                      title: 'Penawaran',
                      subtitle: 'Cek permintaan masuk',
                      accentColor: AppColors.warmOrange,
                      accentBg: AppColors.orangeSoft,
                      onTap: () => context.go('/offers'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.work_outline_rounded,
                      title: 'Pekerjaan',
                      subtitle: 'Pantau tugas aktif',
                      accentColor: AppColors.sage,
                      accentBg: AppColors.sageSoft,
                      onTap: () => context.go('/bookings'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.handyman_outlined,
                      title: 'Keahlian',
                      subtitle: '${profile.skills.length} layanan aktif',
                      accentColor: AppColors.sage,
                      accentBg: AppColors.sageSoft,
                      onTap: () => context.push('/skills'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.calendar_month_outlined,
                      title: 'Jadwal',
                      subtitle: '$activeSlotsCount slot aktif',
                      accentColor: AppColors.sage,
                      accentBg: AppColors.sageSoft,
                      onTap: () => context.push('/availability'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.verified_user_outlined,
                      title: 'Dokumen KYC',
                      subtitle: profile.verificationStatus == 'verified'
                          ? 'Terverifikasi'
                          : 'Unggah berkas',
                      accentColor: AppColors.sage,
                      accentBg: AppColors.sageSoft,
                      onTap: () => context.push('/documents'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.star_outline_rounded,
                      title: 'Ulasan',
                      subtitle: profile.ratingAvg != null &&
                              profile.ratingAvg! > 0
                          ? 'Rating ${profile.ratingAvg!.toStringAsFixed(1)} / 5'
                          : 'Belum ada ulasan',
                      accentColor: AppColors.sage,
                      accentBg: AppColors.sageSoft,
                      onTap: () => context.push('/reviews'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Dompet & Payout',
                      subtitle: 'Saldo, komisi & penarikan',
                      accentColor: AppColors.sage,
                      accentBg: AppColors.sageSoft,
                      onTap: () => context.push('/wallet'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 260),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MitraSectionHeader(title: 'Lokasi Kerja'),
              const SizedBox(height: AppSpacing.sm),
              SrkHairlineCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                borderColor: AppColors.border,
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: 60,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _LocationMotifPainter(
                            hasLocation: location != null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (location != null) ...[
                      Text(
                        '${location.latitude.toStringAsFixed(6)}, ${location.longitude.toStringAsFixed(6)}',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Diperbarui: ${formatWitaDateTime(location.recordedAt)}'
                        '${location.accuracyM != null ? ' \u2022 Akurasi \u00B1${location.accuracyM!.round()} m' : ''}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ] else
                      Text(
                        'Lokasi kerja belum diatur. Perbarui koordinat agar jarak penawaran dapat dihitung akurat.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () => _openUpdateLocation(location),
                      icon: const Icon(Icons.my_location_outlined, size: 18),
                      label: const Text('Perbarui Lokasi'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SrkPressScale(
        child: Material(
          color: AppColors.white.withValues(alpha: 0.92),
          shape: const CircleBorder(
            side: BorderSide(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, size: 20, color: AppColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _MitraHeroCard extends StatelessWidget {
  const _MitraHeroCard({
    required this.initials,
    required this.title,
    required this.subtitle,
    required this.regionCode,
    required this.verificationStatus,
    required this.onViewOffers,
    required this.onEditProfile,
    this.bio,
  });

  final String initials;
  final String title;
  final String subtitle;
  final String regionCode;
  final String? bio;
  final String verificationStatus;
  final VoidCallback onViewOffers;
  final VoidCallback onEditProfile;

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
              child: CustomPaint(painter: _HeroMotifPainter()),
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
                      code: initials,
                      size: 46,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      foregroundColor: AppColors.white,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          buildVerificationBadge(verificationStatus),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              regionCode,
                              style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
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
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.84),
                  ),
                ),
                if (bio?.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Text(
                    bio!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SrkPressScale(
                      child: FilledButton(
                        onPressed: onViewOffers,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.warmOrange,
                          foregroundColor: AppColors.ink,
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: const Text('Lihat Penawaran'),
                      ),
                    ),
                    SrkPressScale(
                      child: OutlinedButton(
                        onPressed: onEditProfile,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.34),
                          ),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Edit Profil'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMotifPainter extends CustomPainter {
  const _HeroMotifPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.32),
      size.shortestSide * 0.48,
      fillPaint,
    );

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.32),
      size.shortestSide * 0.66,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LocationMotifPainter extends CustomPainter {
  const _LocationMotifPainter({required this.hasLocation});

  final bool hasLocation;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.sageSoft,
    );

    final curvePaint = Paint()
      ..color = AppColors.softSage.withValues(alpha: hasLocation ? 0.72 : 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    final start = Offset(size.width * 0.12, size.height * 0.68);
    final end = Offset(size.width * 0.88, size.height * 0.36);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        size.width * 0.38,
        size.height * 0.24,
        size.width * 0.62,
        size.height * 0.86,
        end.dx,
        end.dy,
      );
    canvas.drawPath(path, curvePaint);

    canvas.drawCircle(
      start,
      6.5,
      Paint()..color = AppColors.warmOrange,
    );
    canvas.drawCircle(
      end,
      7.0,
      Paint()..color = hasLocation ? AppColors.sage : AppColors.inkMuted,
    );
  }

  @override
  bool shouldRepaint(covariant _LocationMotifPainter oldDelegate) =>
      oldDelegate.hasLocation != hasLocation;
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
    required this.textColor,
    required this.message,
  });

  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;
  final Color textColor;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textColor,
                    height: 1.4,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.accentIcon,
  });

  final String label;
  final String value;
  final Widget? accentIcon;

  @override
  Widget build(BuildContext context) {
    return SrkHairlineCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: AppColors.border,
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        letterSpacing: -0.2,
                      ),
                ),
              ),
              if (accentIcon != null) ...[
                const SizedBox(width: 4),
                accentIcon!,
              ],
            ],
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.inkMuted,
                ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.accentBg,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final Color accentBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SrkHairlineCard(
      padding: const EdgeInsets.all(14),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: AppColors.border,
      radius: 18,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accentBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.inkMuted,
                ),
          ),
        ],
      ),
    );
  }
}

class _MitraOnboardingView extends ConsumerStatefulWidget {
  const _MitraOnboardingView({this.user});

  final AuthUser? user;

  @override
  ConsumerState<_MitraOnboardingView> createState() =>
      _MitraOnboardingViewState();
}

class _MitraOnboardingViewState extends ConsumerState<_MitraOnboardingView> {
  final _formKey = GlobalKey<FormState>();
  final _businessCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  double _radiusKm = 10;
  bool _acceptsSos = false;
  bool _submitting = false;

  @override
  void dispose() {
    _businessCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      await ref.read(mitraRepositoryProvider).createProfile(
            businessName: _businessCtrl.text.trim(),
            bio: _bioCtrl.text.trim(),
            serviceRadiusM: (_radiusKm * 1000).round(),
            acceptsSos: _acceptsSos,
          );
      ref.invalidate(mitraProfileProvider);
      if (!mounted) return;
      showMitraSnackBar(
        context,
        'Profil mitra berhasil dibuat. Menunggu verifikasi admin.',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SrkFadeSlideIn(
      child: SrkHairlineCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        borderColor: AppColors.border,
        radius: 24,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Lengkapi Profil Mitra',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Halo ${widget.user?.name ?? 'Mitra'}. Daftar profil teknisi untuk wilayah Makassar (ID-SN-MKS) sebelum menerima penawaran.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _businessCtrl,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Nama Usaha / Bengkel (Opsional)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bioCtrl,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Ringkasan Pengalaman (Opsional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Radius Layanan',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${_radiusKm.round()} km',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.sageDark,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _radiusKm,
                min: 1,
                max: 50,
                divisions: 49,
                label: '${_radiusKm.round()} km',
                onChanged: _submitting
                    ? null
                    : (v) => setState(() => _radiusKm = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _acceptsSos,
                onChanged: _submitting
                    ? null
                    : (v) => setState(() => _acceptsSos = v),
                title: const Text('Terima Panggilan SOS'),
                subtitle: const Text('Siaga untuk permintaan darurat rumah'),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : const Text('Daftar Profil Mitra'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.profile});

  final MitraProfileModel profile;

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _businessCtrl;
  late final TextEditingController _bioCtrl;
  late double _radiusKm;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _businessCtrl =
        TextEditingController(text: widget.profile.businessName ?? '');
    _bioCtrl = TextEditingController(text: widget.profile.bio ?? '');
    _radiusKm =
        (widget.profile.serviceRadiusM / 1000).round().clamp(1, 50).toDouble();
  }

  @override
  void dispose() {
    _businessCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final name = _businessCtrl.text.trim();
    final bio = _bioCtrl.text.trim();
    try {
      await ref.read(mitraRepositoryProvider).updateProfile(
            businessName: name.isEmpty ? null : name,
            clearBusinessName: name.isEmpty,
            bio: bio.isEmpty ? null : bio,
            clearBio: bio.isEmpty,
            serviceRadiusM: (_radiusKm * 1000).round(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Edit Profil & Radius',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _businessCtrl,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Nama Usaha (Kosongkan untuk menghapus)',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bioCtrl,
                  maxLength: 1000,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Bio Teknisi (Opsional)',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Radius Layanan',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${_radiusKm.round()} km',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.sageDark,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _radiusKm,
                  min: 1,
                  max: 50,
                  divisions: 49,
                  label: '${_radiusKm.round()} km',
                  onChanged:
                      _saving ? null : (v) => setState(() => _radiusKm = v),
                ),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: const TextStyle(color: AppColors.dangerDark),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Text('Simpan Perubahan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationUpdateSheet extends ConsumerStatefulWidget {
  const _LocationUpdateSheet({this.initialLocation});

  final MitraLocationModel? initialLocation;

  @override
  ConsumerState<_LocationUpdateSheet> createState() =>
      _LocationUpdateSheetState();
}

class _LocationUpdateSheetState extends ConsumerState<_LocationUpdateSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final TextEditingController _accCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _latCtrl = TextEditingController(
      text: widget.initialLocation?.latitude.toStringAsFixed(6) ?? '',
    );
    _lngCtrl = TextEditingController(
      text: widget.initialLocation?.longitude.toStringAsFixed(6) ?? '',
    );
    _accCtrl = TextEditingController(
      text: widget.initialLocation?.accuracyM?.round().toString() ?? '',
    );
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _accCtrl.dispose();
    super.dispose();
  }

  double? _parseNumber(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  void _fillMakassarCenter() {
    _latCtrl.text = '-5.147665';
    _lngCtrl.text = '119.432731';
    _accCtrl.text = '25';
    setState(() => _error = null);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final lat = _parseNumber(_latCtrl.text)!;
    final lng = _parseNumber(_lngCtrl.text)!;
    final accuracy = _parseNumber(_accCtrl.text);

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(mitraRepositoryProvider).updateLocation(
            lat: lat,
            lng: lng,
            accuracyM: accuracy,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Perbarui Lokasi Kerja',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _saving ? null : _fillMakassarCenter,
                    icon: const Icon(Icons.pin_drop_outlined, size: 18),
                    label: const Text('Gunakan Titik Pusat Makassar'),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextFormField(
                  controller: _latCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Latitude (-90 s/d 90)',
                  ),
                  validator: (v) {
                    final n = _parseNumber(v ?? '');
                    if (n == null || n < -90 || n > 90) {
                      return 'Latitude tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _lngCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Longitude (-180 s/d 180)',
                  ),
                  validator: (v) {
                    final n = _parseNumber(v ?? '');
                    if (n == null || n < -180 || n > 180) {
                      return 'Longitude tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _accCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Akurasi Meter (Opsional)',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final n = _parseNumber(v);
                    if (n == null || n < 0 || n > 50000) {
                      return 'Masukkan angka 0 - 50000';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(color: AppColors.dangerDark),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Text('Simpan Lokasi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}