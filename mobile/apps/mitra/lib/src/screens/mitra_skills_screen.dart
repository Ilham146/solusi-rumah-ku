import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

class MitraSkillsScreen extends ConsumerStatefulWidget {
  const MitraSkillsScreen({super.key});

  @override
  ConsumerState<MitraSkillsScreen> createState() => _MitraSkillsScreenState();
}

class _MitraSkillsScreenState extends ConsumerState<MitraSkillsScreen> {
  final Map<String, int> _selected = {};
  bool _initialized = false;
  bool _saving = false;

  void _seedFromProfile(MitraProfileModel profile) {
    if (_initialized) return;
    for (final skill in profile.skills) {
      if (skill.serviceSlug.isNotEmpty && skill.isActive) {
        _selected[skill.serviceSlug] = skill.experienceYears.clamp(0, 60);
      }
    }
    _initialized = true;
  }

  Future<void> _save() async {
    if (_selected.length > 30) {
      showMitraSnackBar(
        context,
        'Maksimal 30 keahlian layanan.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final skills = [
        for (final entry in _selected.entries)
          MitraSkillModel(
            serviceSlug: entry.key,
            experienceYears: entry.value,
            isActive: true,
          ),
      ];
      await ref.read(mitraRepositoryProvider).syncSkills(skills);
      ref.invalidate(mitraProfileProvider);
      if (!mounted) return;
      showMitraSnackBar(context, 'Keahlian layanan berhasil disimpan.');
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(mitraProfileProvider);
    final servicesAsync = ref.watch(serviceCatalogProvider);

    Widget body;
    if (profileAsync is AsyncLoading || servicesAsync is AsyncLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (profileAsync is AsyncError) {
      final err = profileAsync.error;
      body = Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: MitraErrorRetryCard(
          message:
              err is ApiException ? err.message : 'Gagal memuat profil mitra.',
          onRetry: () => ref.invalidate(mitraProfileProvider),
        ),
      );
    } else if (servicesAsync is AsyncError) {
      final err = servicesAsync.error;
      body = Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: MitraErrorRetryCard(
          message: err is ApiException
              ? err.message
              : 'Gagal memuat katalog layanan.',
          onRetry: () => ref.invalidate(serviceCatalogProvider),
        ),
      );
    } else {
      final profile = profileAsync.value;
      final services = servicesAsync.value ?? const <ServiceModel>[];

      if (profile == null) {
        body = Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: MitraEmptyStateCard(
            icon: Icons.person_outline,
            title: 'Profil Mitra Belum Ada',
            message: 'Lengkapi profil mitra di Beranda terlebih dahulu.',
            actionLabel: 'Kembali',
            onAction: () => context.pop(),
          ),
        );
      } else {
        _seedFromProfile(profile);
        body = Column(
          children: [
            Expanded(
              child: services.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.md),
                        child: MitraEmptyStateCard(
                          icon: Icons.handyman_outlined,
                          title: 'Belum Ada Layanan Aktif',
                          message:
                              'Katalog layanan belum tersedia saat ini.',
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: services.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final service = services[index];
                        final years = _selected[service.slug];
                        final isSelected = years != null;

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Column(
                              children: [
                                CheckboxListTile(
                                  value: isSelected,
                                  onChanged: _saving
                                      ? null
                                      : (checked) {
                                          setState(() {
                                            if (checked == true) {
                                              _selected[service.slug] = 0;
                                            } else {
                                              _selected.remove(service.slug);
                                            }
                                          });
                                        },
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          service.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (service.isEmergency) ...[
                                        const SizedBox(width: 6),
                                        const EmergencyBadge(),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    [
                                      if (service.categoryName != null)
                                        service.categoryName!,
                                      if (service.basePrice != null)
                                        'Mulai ${formatRupiah(service.basePrice)}',
                                    ].join(' • '),
                                  ),
                                ),
                                if (isSelected)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      12,
                                      10,
                                    ),
                                    child: Row(
                                      children: [
                                        const Expanded(
                                          child: Text(
                                            'Pengalaman kerja',
                                            style: TextStyle(
                                              color: AppColors.inkMuted,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: (_saving || years <= 0)
                                              ? null
                                              : () => setState(
                                                    () => _selected[
                                                        service.slug] = years - 1,
                                                  ),
                                          icon: const Icon(
                                            Icons.remove_circle_outline,
                                          ),
                                        ),
                                        SizedBox(
                                          width: 56,
                                          child: Text(
                                            '$years thn',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: (_saving || years >= 60)
                                              ? null
                                              : () => setState(
                                                    () => _selected[
                                                        service.slug] = years + 1,
                                                  ),
                                          icon: const Icon(
                                            Icons.add_circle_outline,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${_selected.length} dari maksimal 30 layanan dipilih',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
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
                          : const Text('Simpan Keahlian'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Keahlian Layanan')),
      body: body,
    );
  }
}