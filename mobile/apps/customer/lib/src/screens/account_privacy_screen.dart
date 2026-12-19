import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkAmbientBackdrop, SrkHairlineCard;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

const _dangerSoft = Color(0xFFFDECEA);
const _dangerDark = Color(0xFF7D1914);

class AccountPrivacyScreen extends ConsumerStatefulWidget {
  const AccountPrivacyScreen({super.key});

  @override
  ConsumerState<AccountPrivacyScreen> createState() =>
      _AccountPrivacyScreenState();
}

class _AccountPrivacyScreenState extends ConsumerState<AccountPrivacyScreen> {
  final _nameCtrl = TextEditingController();
  bool _nameInitialized = false;
  bool _savingProfile = false;
  bool _loggingOut = false;
  String? _togglingConsentId;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    ref.invalidate(currentUserProvider);
    ref.invalidate(aiConsentsProvider);
    try {
      await Future.wait([
        ref.read(currentUserProvider.future),
        ref.read(aiConsentsProvider.future),
      ]);
    } catch (_) {}
  }

  Future<void> _saveName() async {
    final trimmed = _nameCtrl.text.trim();
    if (trimmed.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama minimal 2 karakter.')),
      );
      return;
    }

    setState(() => _savingProfile = true);
    try {
      await ref.read(authRepositoryProvider).updateMe(name: trimmed);
      if (!mounted) return;
      ref.invalidate(currentUserProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _toggleConsent(AiConsentRecordModel record) async {
    if (!record.canToggleCustomerPhoto) return;
    final next = !record.isGranted;
    setState(() => _togglingConsentId = record.publicId);
    try {
      await ref.read(bookingRepositoryProvider).updatePhotoAiConsent(
            record.bookingPublicId!,
            record.sourcePublicId!,
            isGranted: next,
          );
      if (!mounted) return;
      ref.invalidate(aiConsentsProvider);
      ref.invalidate(bookingDetailProvider(record.bookingPublicId!));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            next
                ? 'Izin pelatihan AI diaktifkan kembali.'
                : 'Izin pelatihan AI berhasil dicabut.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _togglingConsentId = null);
    }
  }

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    try {
      await ref.read(authRepositoryProvider).logout();
      if (!mounted) return;
      context.go('/auth');
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);
    final consentsAsync = ref.watch(aiConsentsProvider);
    final textTheme = Theme.of(context).textTheme;

    if (!_nameInitialized && userAsync is AsyncData<AuthUser>) {
      _nameCtrl.text = userAsync.value.name;
      _nameInitialized = true;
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
            'Akun & Privasi AI',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              SrkHairlineCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                color: AppColors.white.withValues(alpha: 0.96),
                borderColor: AppColors.border,
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profil Akun',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    switch (userAsync) {
                      AsyncData(:final value) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Nama Lengkap',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'No. HP: ${value.phone}${value.phoneVerified ? ' (terverifikasi)' : ''}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                            if (value.email != null && value.email!.isNotEmpty)
                              Text(
                                'Email: ${value.email}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            const SizedBox(height: AppSpacing.md),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _savingProfile ? null : _saveName,
                                child: Text(
                                  _savingProfile
                                      ? 'Menyimpan...'
                                      : 'Simpan Nama',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      AsyncError(:final error) => Text(
                          'Gagal memuat profil: $error',
                          style: textTheme.bodySmall?.copyWith(
                            color: _dangerDark,
                          ),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.sage,
                            ),
                          ),
                        ),
                    },
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SrkHairlineCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                color: AppColors.white.withValues(alpha: 0.96),
                borderColor: AppColors.border,
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Riwayat Izin Pelatihan AI',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Foto Anda default tidak dipakai untuk pelatihan AI. Anda dapat mencabut atau mengaktifkan kembali izin kapan saja.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.inkMuted,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    switch (consentsAsync) {
                      AsyncData(:final value) when value.isEmpty => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Belum ada catatan izin AI. Saat Anda mengunggah foto dengan opsi izin diaktifkan, riwayatnya akan muncul di sini.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ),
                      AsyncData(:final value) => Column(
                          children: [
                            for (final record in value)
                              _ConsentRecordTile(
                                record: record,
                                busy: _togglingConsentId == record.publicId,
                                onToggle: record.canToggleCustomerPhoto
                                    ? () => _toggleConsent(record)
                                    : null,
                                onOpenBooking: (record.bookingPublicId != null &&
                                        record.bookingPublicId!.isNotEmpty)
                                    ? () => context.push(
                                          '/bookings/${record.bookingPublicId}',
                                        )
                                    : null,
                              ),
                          ],
                        ),
                      AsyncError(:final error) => Text(
                          'Gagal memuat riwayat izin: $error',
                          style: textTheme.bodySmall?.copyWith(
                            color: _dangerDark,
                          ),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.sage,
                            ),
                          ),
                        ),
                    },
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _loggingOut ? null : _logout,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _dangerDark,
                  side: BorderSide(color: _dangerDark.withValues(alpha: 0.35)),
                  backgroundColor: _dangerSoft.withValues(alpha: 0.5),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(_loggingOut ? 'Keluar...' : 'Keluar Akun'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsentRecordTile extends StatelessWidget {
  const _ConsentRecordTile({
    required this.record,
    required this.busy,
    this.onToggle,
    this.onOpenBooking,
  });

  final AiConsentRecordModel record;
  final bool busy;
  final VoidCallback? onToggle;
  final VoidCallback? onOpenBooking;

  @override
  Widget build(BuildContext context) {
    final label = record.photoType != null
        ? 'Foto ${bookingPhotoTypeLabel(record.photoType!)}'
        : record.sourceType;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            record.isGranted
                ? Icons.verified_user_outlined
                : Icons.privacy_tip_outlined,
            size: 18,
            color: record.isGranted ? AppColors.sage : AppColors.inkMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: onOpenBooking,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$label • ${record.consentVersion}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    record.isGranted ? 'Status: Aktif' : 'Status: Dicabut',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: record.isGranted
                          ? AppColors.sage
                          : AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (busy)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.sage,
              ),
            )
          else if (onToggle != null)
            TextButton(
              onPressed: onToggle,
              child: Text(
                record.isGranted ? 'Cabut' : 'Aktifkan',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: record.isGranted ? _dangerDark : AppColors.sage,
                ),
              ),
            ),
        ],
      ),
    );
  }
}