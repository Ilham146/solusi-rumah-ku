import 'package:core/core.dart';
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

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(mitraProfileProvider);
    final authUserAsync = ref.watch(authUserProvider);
    final user = switch (authUserAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda Mitra'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: _confirmLogout,
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: switch (profileAsync) {
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          AsyncError(:final error) => ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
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
          AsyncData(:final value) when value == null =>
            _MitraOnboardingView(user: user),
          AsyncData(:final value) => _buildDashboard(context, value!, user),
        },
      ),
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

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.businessName?.isNotEmpty == true
                                ? profile.businessName!
                                : (user?.name ?? 'Mitra Solusi Rumah Ku'),
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          if (user != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${user.name} • ${user.phone}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    buildVerificationBadge(profile.verificationStatus),
                  ],
                ),
                if (profile.bio?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    profile.bio!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
                if (profile.verificationNotes?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.orangeSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Catatan admin: ${profile.verificationNotes!}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.orangeDark,
                      ),
                    ),
                  ),
                ],
                if (!profile.isVerified) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.sageSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Status Online aktif setelah profil diverifikasi admin. Sambil menunggu, lengkapi keahlian, jadwal, dan lokasi Anda.',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.sageDark,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => _openEditProfile(profile),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit Profil & Radius'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'Rating',
                value: profile.ratingAvg != null
                    ? profile.ratingAvg!.toStringAsFixed(1)
                    : '-',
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
                label: 'Radius',
                value: '$radiusKm km',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const MitraSectionHeader(title: 'Status Operasional'),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                value: profile.isOnline,
                onChanged:
                    (!_updating && (profile.isVerified || profile.isOnline))
                        ? (val) => _updateToggle(isOnline: val)
                        : null,
                title: const Text('Status Online'),
                subtitle: Text(
                  profile.isVerified
                      ? (profile.isOnline
                          ? 'Menerima penawaran di area ${profile.regionCode}'
                          : 'Sedang tidak menerima penawaran baru')
                      : 'Tersedia setelah profil terverifikasi',
                ),
              ),
              const Divider(),
              SwitchListTile(
                value: profile.acceptsSos,
                onChanged:
                    _updating ? null : (val) => _updateToggle(acceptsSos: val),
                title: const Text('Terima Panggilan SOS'),
                subtitle: const Text(
                  'Prioritas untuk permintaan darurat rumah di Makassar',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const MitraSectionHeader(title: 'Lokasi Kerja'),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (location != null) ...[
                  Text(
                    '${location.latitude.toStringAsFixed(6)}, ${location.longitude.toStringAsFixed(6)}',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Diperbarui: ${formatWitaDateTime(location.recordedAt)}'
                    '${location.accuracyM != null ? ' • Akurasi ±${location.accuracyM!.round()} m' : ''}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ] else
                  Text(
                    'Lokasi kerja belum diatur. Perbarui koordinat agar jarak penawaran dapat dihitung.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () => _openUpdateLocation(location),
                  icon: const Icon(Icons.my_location_outlined, size: 18),
                  label: const Text('Perbarui Lokasi'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const MitraSectionHeader(title: 'Pengaturan Layanan'),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.handyman_outlined,
                  color: AppColors.sage,
                ),
                title: const Text('Keahlian Layanan'),
                subtitle: Text('${profile.skills.length} layanan aktif'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/skills'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(
                  Icons.calendar_month_outlined,
                  color: AppColors.sage,
                ),
                title: const Text('Jadwal Ketersediaan'),
                subtitle: Text('$activeSlotsCount slot aktif'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/availability'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.inkMuted,
                  ),
            ),
          ],
        ),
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

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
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
                      const Text('Radius Layanan'),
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
                    subtitle: const Text(
                      'Siaga untuk permintaan darurat rumah',
                    ),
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
        ),
      ],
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
          20,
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
                    const Text('Radius Layanan'),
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
          20,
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