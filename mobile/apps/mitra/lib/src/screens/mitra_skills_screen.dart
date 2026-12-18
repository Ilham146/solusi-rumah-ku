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

  String _skillMonogram(ServiceModel service) {
    final value = '${service.slug.toLowerCase()} ${service.name.toLowerCase()}';
    if (value.contains('listrik') || value.contains('korslet')) return 'EL';
    if (value.contains('pipa') ||
        value.contains('air') ||
        value.contains('pompa')) {
      return 'AP';
    }
    if (RegExp(r'\bac\b').hasMatch(value) || value.contains('air-con')) {
      return 'AC';
    }
    if (value.contains('kunci') || value.contains('pintu')) return 'KP';
    if (value.contains('atap') || value.contains('bocor')) return 'AT';
    if (value.contains('bersih') || value.contains('clean')) return 'CL';
    if (value.contains('cat') || value.contains('dinding')) return 'CT';
    if (value.contains('gas') || value.contains('api')) return 'GS';
    if (value.contains('elektronik') || value.contains('kulkas')) return 'EK';

    final cleaned =
        service.name.replaceAll(RegExp(r'[^a-zA-Z0-9\s-]'), '').trim();
    final parts = cleaned
        .split(RegExp(r'[\s-]+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (parts.isNotEmpty && parts.first.length >= 2) {
      return parts.first.substring(0, 2).toUpperCase();
    }
    return service.isEmergency ? 'SO' : 'SR';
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
      body = const Center(
        child: CircularProgressIndicator(
          color: AppColors.sage,
          strokeWidth: 2.5,
        ),
      );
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
            icon: Icons.person_outline_rounded,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.sageSoft.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.softSage.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppColors.sage,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Pilih layanan yang Anda kuasai dan sesuaikan lama pengalaman kerja.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.sageDark,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: services.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.md),
                        child: MitraEmptyStateCard(
                          icon: Icons.handyman_outlined,
                          title: 'Belum Ada Layanan Aktif',
                          message: 'Katalog layanan belum tersedia saat ini.',
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        AppSpacing.lg,
                      ),
                      itemCount: services.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final service = services[index];
                        final years = _selected[service.slug];
                        final isSelected = years != null;

                        return SrkFadeSlideIn(
                          delay: Duration(
                            milliseconds: (index.clamp(0, 6)) * 28,
                          ),
                          child: SrkHairlineCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            color: AppColors.white.withValues(alpha: 0.96),
                            borderColor: isSelected
                                ? AppColors.softSage.withValues(alpha: 0.65)
                                : AppColors.border,
                            radius: 18,
                            child: Column(
                              children: [
                                CheckboxListTile(
                                  controlAffinity:
                                      ListTileControlAffinity.trailing,
                                  activeColor: AppColors.sage,
                                  checkColor: AppColors.white,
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
                                  secondary: SrkMonogramBadge(
                                    code: _skillMonogram(service),
                                    size: 40,
                                    backgroundColor: service.isEmergency
                                        ? AppColors.dangerSoft
                                        : (isSelected
                                            ? AppColors.sage
                                            : AppColors.sageSoft),
                                    foregroundColor: service.isEmergency
                                        ? AppColors.dangerDark
                                        : (isSelected
                                            ? AppColors.white
                                            : AppColors.sage),
                                  ),
                                  title: Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        service.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      if (service.isEmergency)
                                        const EmergencyBadge(),
                                    ],
                                  ),
                                  subtitle: Text(
                                    [
                                      if (service.categoryName != null)
                                        service.categoryName!,
                                      if (service.basePrice != null)
                                        'Mulai ${formatRupiah(service.basePrice)}',
                                    ].join(' \u2022 '),
                                    style: const TextStyle(
                                      color: AppColors.inkMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                if (isSelected) ...[
                                  const Divider(indent: 14, endIndent: 14),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      8,
                                      12,
                                      8,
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
                                        _StepperIconButton(
                                          icon: Icons.remove_rounded,
                                          onPressed: (_saving || years <= 0)
                                              ? null
                                              : () => setState(
                                                    () => _selected[
                                                        service.slug] = years - 1,
                                                  ),
                                        ),
                                        Container(
                                          width: 68,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.sageSoft,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            '$years thn',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.sageDark,
                                            ),
                                          ),
                                        ),
                                        _StepperIconButton(
                                          icon: Icons.add_rounded,
                                          onPressed: (_saving || years >= 60)
                                              ? null
                                              : () => setState(
                                                    () => _selected[
                                                        service.slug] = years + 1,
                                                  ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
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
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.96),
                  border: const Border(
                    top: BorderSide(color: AppColors.border),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${_selected.length} dari maksimal 30 layanan dipilih',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SrkPressScale(
                      child: FilledButton(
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
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }
    }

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
            'Keahlian Layanan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: body,
      ),
    );
  }
}

class _StepperIconButton extends StatelessWidget {
  const _StepperIconButton({
    required this.icon,
    required this.onPressed,
  });

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Material(
      color: enabled
          ? AppColors.white
          : AppColors.sageSoft.withValues(alpha: 0.45),
      shape: const CircleBorder(
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(
            icon,
            size: 18,
            color: enabled ? AppColors.sageDark : AppColors.inkMuted,
          ),
        ),
      ),
    );
  }
}
