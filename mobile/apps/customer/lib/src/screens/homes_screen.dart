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

class _AddHomeInput {
  const _AddHomeInput({
    required this.name,
    required this.street,
  });

  final String name;
  final String street;
}

class HomesScreen extends ConsumerWidget {
  const HomesScreen({super.key});

  Future<void> _showAddHomeDialog(BuildContext context, WidgetRef ref) async {
    final input = await showDialog<_AddHomeInput>(
      context: context,
      builder: (_) => const _AddHomeDialog(),
    );

    if (input == null || !context.mounted) return;

    try {
      final created = await ref.read(homeRepositoryProvider).createHome(
            name: input.name,
            address: HomeAddressModel(
              label: 'Utama',
              streetAddress:
                  input.street.isEmpty ? 'Tamalanrea, Makassar' : input.street,
              latitude: -5.1477,
              longitude: 119.4327,
            ),
          );
      if (!context.mounted) return;
      ref.read(activeHomeIdProvider.notifier).select(created.publicId);
      ref.invalidate(homesProvider);
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menambah rumah: ${e.message}')),
      );
    }
  }

  Future<void> _deleteHome(
    BuildContext context,
    WidgetRef ref,
    HomeModel home,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Rumah'),
        content: Text('Yakin ingin menghapus "${home.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.white,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(homeRepositoryProvider).deleteHome(home.publicId);
      if (!context.mounted) return;
      if (ref.read(activeHomeIdProvider) == home.publicId) {
        ref.read(activeHomeIdProvider.notifier).clear();
      }
      ref.invalidate(homesProvider);
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus rumah: ${e.message}')),
      );
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authRepositoryProvider).logout();
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal keluar: ${e.message}')),
      );
      return;
    }

    if (!context.mounted) return;
    ref.read(activeHomeIdProvider.notifier).clear();
    ref.invalidate(homesProvider);
    context.go('/auth');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homesAsync = ref.watch(homesProvider);
    final activeHome = ref.watch(activeHomeProvider);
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
            'Rumahku',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Tooltip(
                message: 'Akun & Privasi AI',
                child: SrkPressScale(
                  child: Material(
                    color: AppColors.white.withValues(alpha: 0.92),
                    shape: const CircleBorder(
                      side: BorderSide(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/account'),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.manage_accounts_outlined,
                          size: 19,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Tooltip(
                message: 'Keluar',
                child: SrkPressScale(
                  child: Material(
                    color: AppColors.white.withValues(alpha: 0.92),
                    shape: const CircleBorder(
                      side: BorderSide(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _logout(context, ref),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.logout_rounded,
                          size: 19,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.sage,
          foregroundColor: AppColors.white,
          elevation: 2,
          shape: const StadiumBorder(),
          onPressed: () => _showAddHomeDialog(context, ref),
          icon: const Icon(Icons.add_home_outlined),
          label: const Text(
            'Tambah Rumah',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: () async {
            ref.invalidate(homesProvider);
            try {
              await ref.read(homesProvider.future);
            } catch (_) {
              // Error ditampilkan lewat state homesAsync.error di dalam ListView.
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              96,
            ),
            children: [
              SrkFadeSlideIn(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daftar Properti',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ketuk rumah untuk menjadikannya lokasi aktif di Beranda.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              homesAsync.when(
                loading: () => SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  color: AppColors.white.withValues(alpha: 0.96),
                  borderColor: AppColors.border,
                  radius: 20,
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.sage,
                      strokeWidth: 2.5,
                    ),
                  ),
                ),
                error: (err, _) => SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  color: AppColors.white.withValues(alpha: 0.96),
                  borderColor: AppColors.danger.withValues(alpha: 0.35),
                  radius: 20,
                  child: Column(
                    children: [
                      Text(
                        'Gagal memuat rumah: $err',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton(
                        onPressed: () => ref.invalidate(homesProvider),
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
                data: (homes) {
                  if (homes.isEmpty) {
                    return SrkHairlineCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      color: AppColors.white.withValues(alpha: 0.96),
                      borderColor: AppColors.border,
                      radius: 20,
                      child: Column(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: const BoxDecoration(
                              color: AppColors.sageSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.home_work_outlined,
                              size: 26,
                              color: AppColors.sage,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm + 2),
                          Text(
                            'Belum ada rumah terdaftar.',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Tekan tombol Tambah Rumah untuk mulai mengelola alamat.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return Column(
                    children: [
                      for (var i = 0; i < homes.length; i++) ...[
                        SrkFadeSlideIn(
                          delay: Duration(
                            milliseconds: (i.clamp(0, 6)) * 32,
                          ),
                          child: _HomeCard(
                            home: homes[i],
                            isActive: activeHome?.publicId == homes[i].publicId,
                            onSelect: () => ref
                                .read(activeHomeIdProvider.notifier)
                                .select(homes[i].publicId),
                            onDelete: () =>
                                _deleteHome(context, ref, homes[i]),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm + 2),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fitur Rumah Tangga',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const _UpcomingModuleTile(
                      icon: Icons.calendar_month_outlined,
                      title: 'Kalender Perawatan & Tagihan',
                      phaseLabel: 'Phase 3 \u00b7 WITA',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const _UpcomingModuleTile(
                      icon: Icons.shopping_cart_outlined,
                      title: 'Daftar Belanja Keluarga',
                      phaseLabel: 'Phase 3',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const _UpcomingModuleTile(
                      icon: Icons.group_outlined,
                      title: 'Anggota Keluarga & Undangan',
                      phaseLabel: 'Phase 3',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const _UpcomingModuleTile(
                      icon: Icons.folder_shared_outlined,
                      title: 'Brankas Digital Privat',
                      phaseLabel: 'Phase 5',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _homeMonogram(String name) {
  final cleaned = name.replaceAll(RegExp(r'[^a-zA-Z0-9\s-]'), '').trim();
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
  if (parts.isNotEmpty && parts.first.isNotEmpty) {
    return parts.first[0].toUpperCase();
  }
  return 'RM';
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.home,
    required this.isActive,
    required this.onSelect,
    required this.onDelete,
  });

  final HomeModel home;
  final bool isActive;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final primaryAddress = home.addresses.isEmpty
        ? null
        : home.addresses.firstWhere(
            (a) => a.isPrimary,
            orElse: () => home.addresses.first,
          );
    final textTheme = Theme.of(context).textTheme;

    return SrkHairlineCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: isActive
          ? AppColors.sageSoft
          : AppColors.white.withValues(alpha: 0.96),
      borderColor: isActive ? AppColors.sage : AppColors.border,
      radius: 20,
      onTap: onSelect,
      child: Row(
        children: [
          SrkMonogramBadge(
            code: _homeMonogram(home.name),
            size: 42,
            backgroundColor: isActive ? AppColors.sage : AppColors.sageSoft,
            foregroundColor: isActive ? AppColors.white : AppColors.sageDark,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        home.name,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isActive ? AppColors.sageDark : AppColors.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isActive) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.sage,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Aktif',
                          style: textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  primaryAddress?.streetAddress ?? home.regionCode,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: isActive ? AppColors.sageDark : AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            color: AppColors.inkMuted,
            tooltip: 'Hapus rumah',
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _UpcomingModuleTile extends StatelessWidget {
  const _UpcomingModuleTile({
    required this.icon,
    required this.title,
    required this.phaseLabel,
  });

  final IconData icon;
  final String title;
  final String phaseLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SrkHairlineCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: AppColors.border,
      radius: 18,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.sageSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.sage, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              phaseLabel,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddHomeDialog extends StatefulWidget {
  const _AddHomeDialog();

  @override
  State<_AddHomeDialog> createState() => _AddHomeDialogState();
}

class _AddHomeDialogState extends State<_AddHomeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _streetCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(
      context,
      _AddHomeInput(
        name: _nameCtrl.text.trim(),
        street: _streetCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Tambah Rumah'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama Rumah'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _streetCtrl,
              decoration: const InputDecoration(labelText: 'Alamat Lengkap'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 44),
          ),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
