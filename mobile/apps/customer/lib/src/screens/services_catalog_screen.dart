import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkAmbientBackdrop, SrkFadeSlideIn, SrkHairlineCard, SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

const _dangerSoft = Color(0xFFFDECEA);
const _dangerDark = Color(0xFF7D1914);

class ServicesCatalogScreen extends ConsumerStatefulWidget {
  const ServicesCatalogScreen({
    super.key,
    this.initialEmergencyOnly = false,
    this.initialCategorySlug,
  });

  final bool initialEmergencyOnly;
  final String? initialCategorySlug;

  @override
  ConsumerState<ServicesCatalogScreen> createState() =>
      _ServicesCatalogScreenState();
}

class _ServicesCatalogScreenState extends ConsumerState<ServicesCatalogScreen> {
  final _searchController = TextEditingController();
  late bool _emergencyOnly = widget.initialEmergencyOnly;
  late String? _categorySlug = widget.initialCategorySlug;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final filter = ServiceFilter(
      categorySlug: _emergencyOnly ? null : _categorySlug,
      emergency: _emergencyOnly,
    );
    final categoriesAsync = ref.watch(serviceCategoriesProvider);
    final servicesAsync = ref.watch(servicesProvider(filter));
    final query = _searchController.text.trim().toLowerCase();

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
          title: Text(
            _emergencyOnly ? 'SOS Rumah' : 'Katalog Layanan',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: SrkFadeSlideIn(
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Cari layanan rumah...',
                        fillColor: AppColors.white.withValues(alpha: 0.96),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.softSage,
                        ),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        _CatalogFilterPill(
                          label: 'Reguler',
                          selected: !_emergencyOnly,
                          onTap: () => setState(() => _emergencyOnly = false),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        _CatalogFilterPill(
                          label: 'SOS Darurat',
                          selected: _emergencyOnly,
                          isDanger: true,
                          icon: Icons.warning_amber_rounded,
                          onTap: () => setState(() {
                            _emergencyOnly = true;
                            _categorySlug = null;
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (!_emergencyOnly)
              switch (categoriesAsync) {
                AsyncData(:final value) when value.isNotEmpty => SizedBox(
                    height: 46,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 4,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: value.length + 1,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return _CatalogFilterPill(
                            label: 'Semua',
                            compact: true,
                            selected: _categorySlug == null,
                            onTap: () => setState(() => _categorySlug = null),
                          );
                        }
                        final cat = value[index - 1];
                        final isSelected = _categorySlug == cat.slug;
                        return _CatalogFilterPill(
                          label: cat.name,
                          compact: true,
                          selected: isSelected,
                          onTap: () => setState(
                            () => _categorySlug = isSelected ? null : cat.slug,
                          ),
                        );
                      },
                    ),
                  ),
                _ => const SizedBox.shrink(),
              },
            if (_emergencyOnly)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  color: _dangerSoft,
                  borderColor: AppColors.danger.withValues(alpha: 0.45),
                  radius: 16,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.danger,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Jika ada api, asap tebal, bau gas kuat, atau '
                          'korsleting aktif, segera menjauh dan hubungi '
                          'layanan darurat setempat (112).',
                          style: textTheme.bodySmall?.copyWith(
                            color: _dangerDark,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.sage,
                backgroundColor: AppColors.white,
                onRefresh: () async {
                  ref.invalidate(serviceCategoriesProvider);
                  ref.invalidate(servicesProvider(filter));
                },
                child: switch (servicesAsync) {
                  AsyncLoading() => const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.sage,
                        strokeWidth: 2.5,
                      ),
                    ),
                  AsyncError(:final error) => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      children: [
                        SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.white.withValues(alpha: 0.96),
                          borderColor: AppColors.danger.withValues(alpha: 0.35),
                          radius: 18,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gagal memuat layanan',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: _dangerDark,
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
                                    ref.invalidate(servicesProvider(filter)),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Muat ulang'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  AsyncData(:final value) => () {
                      final filtered = query.isEmpty
                          ? value
                          : value
                              .where(
                                (s) =>
                                    s.name.toLowerCase().contains(query) ||
                                    (s.description
                                            ?.toLowerCase()
                                            .contains(query) ??
                                        false) ||
                                    (s.categoryName
                                            ?.toLowerCase()
                                            .contains(query) ??
                                        false),
                              )
                              .toList();

                      if (filtered.isEmpty) {
                        return ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          children: [
                            SrkHairlineCard(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              color: AppColors.white.withValues(alpha: 0.96),
                              borderColor: AppColors.border,
                              radius: 20,
                              child: Column(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: const BoxDecoration(
                                      color: AppColors.sageSoft,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.search_off_rounded,
                                      color: AppColors.sage,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Tidak ada layanan yang cocok.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: AppColors.inkMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }

                      return ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          AppSpacing.xl,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm + 2),
                        itemBuilder: (context, index) {
                          final service = filtered[index];
                          return SrkFadeSlideIn(
                            delay: Duration(
                              milliseconds: (index.clamp(0, 6)) * 30,
                            ),
                            child: _ServiceCatalogCard(
                              service: service,
                              onTap: () => context.push(
                                '/services/${service.slug}',
                                extra: service,
                              ),
                            ),
                          );
                        },
                      );
                    }(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogFilterPill extends StatelessWidget {
  const _CatalogFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.isDanger = false,
    this.compact = false,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isDanger;
  final bool compact;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final activeBg = isDanger ? AppColors.danger : AppColors.sage;
    final bgColor = selected
        ? activeBg
        : AppColors.white.withValues(alpha: 0.92);
    final borderColor = selected
        ? activeBg
        : (isDanger
            ? AppColors.danger.withValues(alpha: 0.35)
            : AppColors.border);
    final fgColor = selected
        ? AppColors.white
        : (isDanger ? _dangerDark : AppColors.inkMuted);

    return SrkPressScale(
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 13 : 15,
              vertical: compact ? 7 : 9,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: fgColor),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceCatalogCard extends StatelessWidget {
  const _ServiceCatalogCard({
    required this.service,
    required this.onTap,
  });

  final ServiceModel service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isEmergency = service.isEmergency;

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: isEmergency
          ? AppColors.danger.withValues(alpha: 0.35)
          : AppColors.border,
      radius: 20,
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isEmergency ? _dangerSoft : AppColors.sageSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              iconForService(service.slug, isEmergency: isEmergency),
              color: isEmergency ? AppColors.danger : AppColors.sageDark,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        service.name,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    if (isEmergency) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _dangerSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          'SOS',
                          style: textTheme.labelSmall?.copyWith(
                            color: _dangerDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (service.categoryName != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    service.categoryName!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
                if (service.description != null &&
                    service.description!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    service.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                      height: 1.38,
                    ),
                  ),
                ],
                if (service.basePrice != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isEmergency
                          ? _dangerSoft
                          : AppColors.sageSoft.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Mulai ${formatRupiah(service.basePrice)}',
                      style: textTheme.labelSmall?.copyWith(
                        color: isEmergency ? _dangerDark : AppColors.sageDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Icon(
              Icons.chevron_right_rounded,
              color: AppColors.inkMuted,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}
