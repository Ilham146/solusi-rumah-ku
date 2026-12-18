import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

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
    final regularFilter = const ServiceFilter(emergency: false);
    final sosFilter = const ServiceFilter(emergency: true);
    final regularServicesAsync = ref.watch(servicesProvider(regularFilter));
    final sosServicesAsync = ref.watch(servicesProvider(sosFilter));
    final textTheme = Theme.of(context).textTheme;

    final sosCount = switch (sosServicesAsync) {
      AsyncData(:final value) => value.length,
      _ => 5,
    };

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.md,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Solusi Rumah Ku',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            Text(
              'Area layanan awal: Makassar',
              style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: IconButton(
              tooltip: 'Kelola rumah',
              icon: const Icon(Icons.location_on_outlined),
              onPressed: () => context.go('/homes'),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(homesProvider);
          ref.invalidate(servicesProvider(regularFilter));
          ref.invalidate(servicesProvider(sosFilter));
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // Kartu rumah aktif
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => context.go('/homes'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.sageSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.home_outlined,
                          color: AppColors.sageDark,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeHome != null
                                  ? activeHome.name
                                  : switch (homesAsync) {
                                      AsyncLoading() => 'Memuat rumah aktif...',
                                      AsyncError() => 'Rumah belum terhubung',
                                      _ => 'Belum ada rumah aktif',
                                    },
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Preview Scan AI
            Card(
              color: AppColors.sageSoft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.sage),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => context.go('/scan-ai'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.orangeSoft,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.orangeDark),
                            ),
                            child: Text(
                              'PREVIEW',
                              style: textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.orangeDark,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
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
                            color: AppColors.sageDark,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Lihat preview alur foto kendala dan batasan keselamatannya. '
                        'Deteksi otomatis belum aktif pada versi ini.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.sageDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Layanan Reguler Makassar (live API)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Layanan Makassar',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/services'),
                  child: const Text('Lihat semua'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            switch (regularServicesAsync) {
              AsyncLoading() => const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator()),
                ),
              AsyncError(:final error) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gagal memuat katalog layanan',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          error.toString(),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ref.invalidate(servicesProvider(regularFilter)),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              AsyncData(:final value) when value.isEmpty => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      'Belum ada layanan aktif di area Makassar.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                ),
              AsyncData(:final value) => GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: value.length > 9 ? 9 : value.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 0.90,
                  ),
                  itemBuilder: (context, index) {
                    final service = value[index];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => context.push(
                          '/services/${service.slug}',
                          extra: service,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.sageSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  iconForService(service.slug),
                                  color: AppColors.sage,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                service.name,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            },
            const SizedBox(height: AppSpacing.lg),

            // SOS Rumah (live katalog darurat)
            Card(
              color: const Color(0xFFFDF2F1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.danger),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => context.push('/services?emergency=true'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.danger,
                        size: 28,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SOS Rumah',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.danger,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$sosCount kategori darurat dengan panduan '
                              'keselamatan wajib sebelum pemesanan.',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.danger,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}