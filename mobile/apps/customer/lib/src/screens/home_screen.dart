import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkLiveDot,
        SrkMonogramBadge,
        SrkPressScale,
        SrkStatusPill;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greetingForNow() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi,';
    if (hour < 15) return 'Selamat siang,';
    if (hour < 18) return 'Selamat sore,';
    return 'Selamat malam,';
  }

  String _primaryAddressText(HomeModel home) {
    if (home.addresses.isEmpty) return home.regionCode;
    final primary = home.addresses.firstWhere(
      (a) => a.isPrimary,
      orElse: () => home.addresses.first,
    );
    return primary.streetAddress.isNotEmpty
        ? primary.streetAddress
        : home.regionCode;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homesAsync = ref.watch(homesProvider);
    final activeHome = ref.watch(activeHomeProvider);
    const regularFilter = ServiceFilter(emergency: false);
    const sosFilter = ServiceFilter(emergency: true);
    final regularServicesAsync = ref.watch(servicesProvider(regularFilter));
    final sosServicesAsync = ref.watch(servicesProvider(sosFilter));
    final textTheme = Theme.of(context).textTheme;

    final sosCount = switch (sosServicesAsync) {
      AsyncData(:final value) => value.length,
      _ => null,
    };

    final activeHomePillLabel = activeHome != null
        ? activeHome.name
        : switch (homesAsync) {
            AsyncLoading() => 'Memuat...',
            AsyncError() => 'Atur rumah',
            _ => 'Pilih rumah',
          };

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: () async {
            ref.invalidate(homesProvider);
            ref.invalidate(servicesProvider(regularFilter));
            ref.invalidate(servicesProvider(sosFilter));
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              // Top bar: Sapaan & pill rumah aktif
              SrkFadeSlideIn(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greetingForNow(),
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Solusi Rumah Ku',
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
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 168),
                      child: SrkPressScale(
                        child: Material(
                          color: AppColors.sageSoft.withValues(alpha: 0.94),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                            side: BorderSide(
                              color: AppColors.softSage.withValues(alpha: 0.3),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => context.go('/homes'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.home_outlined,
                                    size: 16,
                                    color: AppColors.sageDark,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      activeHomePillLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.sageDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: AppColors.sageDark,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Search bar pill menuju katalog layanan
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 40),
                child: SrkHairlineCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  color: AppColors.white.withValues(alpha: 0.96),
                  borderColor: AppColors.border,
                  radius: 16,
                  onTap: () => context.push('/services'),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppColors.softSage,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Cari jasa atau kebutuhan rumah',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Hero banner Forest Green + CTA Warm Orange
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 80),
                child: _CustomerHeroCard(
                  onExploreServices: () => context.push('/services'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Layanan Makassar (live API dengan badge monogram)
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Butuh bantuan cepat?',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Layanan aktif area Makassar.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.push('/services'),
                          child: const Text('Lihat semua'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    switch (regularServicesAsync) {
                      AsyncLoading() => SrkHairlineCard(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xl,
                            horizontal: AppSpacing.md,
                          ),
                          color: AppColors.white.withValues(alpha: 0.94),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: AppColors.sage,
                                    strokeWidth: 2.4,
                                  ),
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Memuat layanan Makassar...',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      AsyncError(:final error) => SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.white.withValues(alpha: 0.96),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gagal memuat katalog layanan',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.dangerDark,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                error is ApiException
                                    ? error.message
                                    : error.toString(),
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              OutlinedButton.icon(
                                onPressed: () => ref.invalidate(
                                  servicesProvider(regularFilter),
                                ),
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      AsyncData(:final value) when value.isEmpty =>
                        SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.white.withValues(alpha: 0.96),
                          child: Text(
                            'Belum ada layanan aktif di area Makassar.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ),
                      AsyncData(:final value) => GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: value.length > 9 ? 9 : value.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.84,
                          ),
                          itemBuilder: (context, index) {
                            final service = value[index];
                            return SrkHairlineCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 10,
                              ),
                              color: AppColors.white.withValues(alpha: 0.96),
                              borderColor: AppColors.border,
                              radius: 18,
                              onTap: () => context.push(
                                '/services/${service.slug}',
                                extra: service,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SrkMonogramBadge(
                                    code: monogramForService(
                                      service.slug,
                                      name: service.name,
                                    ),
                                    size: 42,
                                    backgroundColor: AppColors.sageSoft,
                                    foregroundColor: AppColors.sage,
                                  ),
                                  const SizedBox(height: 8),
                                  Flexible(
                                    child: Text(
                                      service.name,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.ink,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    },
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Rumah aktif & alamat utama
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 160),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Rumah aktif',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/homes'),
                          child: const Text('Kelola'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SrkHairlineCard(
                      padding: const EdgeInsets.all(14),
                      color: AppColors.white.withValues(alpha: 0.96),
                      borderColor: AppColors.border,
                      radius: 18,
                      onTap: () => context.go('/homes'),
                      child: Row(
                        children: [
                          SrkMonogramBadge(
                            code: activeHome != null ? 'RM' : '+',
                            size: 42,
                            backgroundColor: AppColors.sageSoft,
                            foregroundColor: AppColors.sageDark,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activeHome != null
                                      ? activeHome.name
                                      : switch (homesAsync) {
                                          AsyncLoading() =>
                                            'Memuat rumah aktif...',
                                          AsyncError() =>
                                            'Rumah belum terhubung',
                                          _ => 'Belum ada rumah aktif',
                                        },
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  activeHome != null
                                      ? _primaryAddressText(activeHome)
                                      : switch (homesAsync) {
                                          AsyncLoading() =>
                                            'Menghubungkan ke server',
                                          AsyncError() =>
                                            'Ketuk untuk kelola atau muat ulang',
                                          _ => 'Tambah alamat rumah pertamamu',
                                        },
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.inkMuted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Preview Scan AI
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 200),
                child: SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  color: AppColors.sageSoft.withValues(alpha: 0.94),
                  borderColor: AppColors.softSage.withValues(alpha: 0.45),
                  radius: 20,
                  onTap: () => context.go('/scan-ai'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SrkStatusPill.pending('PREVIEW'),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Scan AI Kendala Rumah',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.sageDark,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 20,
                            color: AppColors.sageDark,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Lihat preview alur foto kendala dan batasan keselamatannya. '
                        'Deteksi otomatis belum aktif pada versi ini.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.sageDark,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // SOS Rumah
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 240),
                child: SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  color: AppColors.dangerSoft.withValues(alpha: 0.95),
                  borderColor: AppColors.danger.withValues(alpha: 0.35),
                  radius: 20,
                  onTap: () => context.push('/services?emergency=true'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.72),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: SrkLiveDot(
                            active: true,
                            activeColor: AppColors.danger,
                            size: 8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SOS Rumah',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.dangerDark,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              sosCount != null
                                  ? '$sosCount kategori darurat rumah dengan panduan keselamatan wajib sebelum pemesanan.'
                                  : 'Layanan darurat rumah dengan panduan keselamatan wajib sebelum pemesanan.',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.ink,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Bukan pengganti layanan darurat pemerintah.',
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.dangerDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.dangerDark,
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
    );
  }
}

class _CustomerHeroCard extends StatelessWidget {
  const _CustomerHeroCard({required this.onExploreServices});

  final VoidCallback onExploreServices;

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
              child: CustomPaint(painter: _CustomerHeroMotifPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Area layanan \u2022 Makassar',
                        style: textTheme.labelSmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Rumah nyaman,\nurusannya lebih mudah.',
                        style: textTheme.titleLarge?.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          height: 1.22,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Temukan bantuan untuk rumahmu.',
                        style: textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.84),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SrkPressScale(
                        child: FilledButton(
                          onPressed: onExploreServices,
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
                          child: const Text('Cari layanan'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.home_rounded,
                    color: AppColors.white,
                    size: 36,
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

class _CustomerHeroMotifPainter extends CustomPainter {
  const _CustomerHeroMotifPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.90, size.height * 0.50),
      size.shortestSide * 0.58,
      fillPaint,
    );

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(
      Offset(size.width * 0.90, size.height * 0.50),
      size.shortestSide * 0.78,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
