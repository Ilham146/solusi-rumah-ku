import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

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

    return Scaffold(
      appBar: AppBar(
        title: Text(_emergencyOnly ? 'SOS Rumah' : 'Katalog Layanan'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari layanan rumah...',
                    prefixIcon: const Icon(Icons.search_rounded),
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
                    ChoiceChip(
                      label: const Text('Reguler'),
                      selected: !_emergencyOnly,
                      onSelected: (_) {
                        setState(() => _emergencyOnly = false);
                      },
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ChoiceChip(
                      label: const Text('SOS Darurat'),
                      selected: _emergencyOnly,
                      selectedColor: const Color(0xFFFDF2F1),
                      onSelected: (_) {
                        setState(() {
                          _emergencyOnly = true;
                          _categorySlug = null;
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!_emergencyOnly)
            switch (categoriesAsync) {
              AsyncData(:final value) when value.isNotEmpty => SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: value.length + 1,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return FilterChip(
                          label: const Text('Semua'),
                          selected: _categorySlug == null,
                          onSelected: (_) =>
                              setState(() => _categorySlug = null),
                        );
                      }
                      final cat = value[index - 1];
                      return FilterChip(
                        label: Text(cat.name),
                        selected: _categorySlug == cat.slug,
                        onSelected: (selected) => setState(
                          () => _categorySlug = selected ? cat.slug : null,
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
              child: Card(
                color: const Color(0xFFFDF2F1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppColors.danger),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Jika ada api, asap tebal, bau gas kuat, atau '
                          'korsleting aktif, segera menjauh dan hubungi '
                          'layanan darurat setempat (112).',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(serviceCategoriesProvider);
                ref.invalidate(servicesProvider(filter));
              },
              child: switch (servicesAsync) {
                AsyncLoading() =>
                  const Center(child: CircularProgressIndicator()),
                AsyncError(:final error) => ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gagal memuat layanan',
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
                                    ref.invalidate(servicesProvider(filter)),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Muat ulang'),
                              ),
                            ],
                          ),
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
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        children: [
                          Center(
                            child: Text(
                              'Tidak ada layanan yang cocok.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final service = filtered[index];
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => context.push(
                              '/services/${service.slug}',
                              extra: service,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: service.isEmergency
                                          ? const Color(0xFFFDF2F1)
                                          : AppColors.sageSoft,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      iconForService(
                                        service.slug,
                                        isEmergency: service.isEmergency,
                                      ),
                                      color: service.isEmergency
                                          ? AppColors.danger
                                          : AppColors.sageDark,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                service.name,
                                                style: textTheme.titleSmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.ink,
                                                ),
                                              ),
                                            ),
                                            if (service.isEmergency)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: AppSpacing.xs,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFFFDF2F1),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: AppColors.danger,
                                                  ),
                                                ),
                                                child: Text(
                                                  'SOS',
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: AppColors.danger,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (service.categoryName != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            service.categoryName!,
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                              color: AppColors.inkMuted,
                                            ),
                                          ),
                                        ],
                                        if (service.description != null &&
                                            service.description!.isNotEmpty) ...[
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            service.description!,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                              color: AppColors.inkMuted,
                                            ),
                                          ),
                                        ],
                                        if (service.basePrice != null) ...[
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            'Mulai ${formatRupiah(service.basePrice)}',
                                            style: textTheme.labelMedium
                                                ?.copyWith(
                                              color: service.isEmergency
                                                  ? AppColors.danger
                                                  : AppColors.sageDark,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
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
                        );
                      },
                    );
                  }(),
              },
            ),
          ),
        ],
      ),
    );
  }
}