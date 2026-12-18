import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

class ServiceBookingScreen extends ConsumerStatefulWidget {
  const ServiceBookingScreen({
    super.key,
    required this.serviceSlug,
    this.initialService,
  });

  final String serviceSlug;
  final ServiceModel? initialService;

  @override
  ConsumerState<ServiceBookingScreen> createState() =>
      _ServiceBookingScreenState();
}

class _ServiceBookingScreenState extends ConsumerState<ServiceBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _problemController = TextEditingController();

  String? _selectedHomePublicId;
  String? _selectedAddressPublicId;
  DateTime? _scheduledAt;
  bool _safetyAccepted = false;
  bool _submitting = false;

  @override
  void dispose() {
    _problemController.dispose();
    super.dispose();
  }

  HomeModel? _resolveHome(List<HomeModel> homes, HomeModel? fallback) {
    if (homes.isEmpty) return null;
    if (_selectedHomePublicId != null) {
      for (final home in homes) {
        if (home.publicId == _selectedHomePublicId) {
          return home;
        }
      }
    }
    return fallback ?? homes.first;
  }

  HomeAddressModel? _resolveAddress(HomeModel? home) {
    if (home == null || home.addresses.isEmpty) return null;
    if (_selectedAddressPublicId != null) {
      for (final address in home.addresses) {
        if (address.publicId != null &&
            address.publicId == _selectedAddressPublicId) {
          return address;
        }
      }
    }
    return home.addresses.firstWhere(
      (a) => a.isPrimary,
      orElse: () => home.addresses.first,
    );
  }

  Future<void> _pickHome(List<HomeModel> homes, HomeModel current) async {
    final picked = await showModalBottomSheet<HomeModel>(
      context: context,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          children: [
            Text(
              'Pilih Rumah',
              style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final home in homes)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  home.publicId == current.publicId
                      ? Icons.home_rounded
                      : Icons.home_outlined,
                  color: AppColors.sageDark,
                ),
                title: Text(home.name),
                subtitle: Text(
                  home.addresses.isNotEmpty
                      ? home.addresses.first.streetAddress
                      : 'Belum ada alamat',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(sheetContext, home),
              ),
          ],
        ),
      ),
    );

    if (picked != null && picked.publicId != current.publicId) {
      setState(() {
        _selectedHomePublicId = picked.publicId;
        _selectedAddressPublicId = null;
      });
      ref.read(activeHomeIdProvider.notifier).select(picked.publicId);
    }
  }

  Future<void> _pickAddress(HomeModel home, HomeAddressModel current) async {
    final picked = await showModalBottomSheet<HomeAddressModel>(
      context: context,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          children: [
            Text(
              'Pilih Alamat',
              style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final address in home.addresses)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  Icons.location_on_outlined,
                  color: address == current
                      ? AppColors.sageDark
                      : AppColors.inkMuted,
                ),
                title: Text(address.label),
                subtitle: Text(address.streetAddress),
                onTap: () => Navigator.pop(sheetContext, address),
              ),
          ],
        ),
      ),
    );

    if (picked != null) {
      setState(() => _selectedAddressPublicId = picked.publicId);
    }
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledAt ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _scheduledAt ?? now.add(const Duration(hours: 2)),
      ),
    );
    if (time == null || !mounted) return;

    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _submitBooking({
    required ServiceModel service,
    required HomeModel home,
    required HomeAddressModel address,
  }) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (service.isEmergency && !_safetyAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Harap setujui disclaimer keselamatan sebelum memesan SOS Rumah.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final booking = await ref.read(bookingRepositoryProvider).createBooking(
            homePublicId: home.publicId,
            homeAddressPublicId: address.publicId,
            serviceSlug: service.slug,
            problemDescription: _problemController.text.trim(),
            scheduledAt: service.isEmergency ? null : _scheduledAt,
            safetyDisclaimerAccepted: service.isEmergency && _safetyAccepted,
          );

      if (!mounted) return;
      ref.invalidate(bookingsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pesanan ${booking.bookingCode} berhasil dibuat.'),
        ),
      );
      context.pushReplacement('/bookings/${booking.publicId}');
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuat pesanan. Coba lagi.')),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final serviceAsync = widget.initialService != null
        ? AsyncData(widget.initialService!)
        : ref.watch(serviceDetailProvider(widget.serviceSlug));
    final homesAsync = ref.watch(homesProvider);
    final activeHome = ref.watch(activeHomeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pesan Layanan'),
      ),
      body: switch (serviceAsync) {
        AsyncLoading() => const Center(child: CircularProgressIndicator()),
        AsyncError(:final error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Layanan tidak dapat dimuat.',
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    error.toString(),
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () =>
                        ref.invalidate(serviceDetailProvider(widget.serviceSlug)),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        AsyncData(value: final service) => () {
            final homes = switch (homesAsync) {
              AsyncData(:final value) => value,
              _ => const <HomeModel>[],
            };
            final selectedHome = _resolveHome(homes, activeHome);
            final selectedAddress = _resolveAddress(selectedHome);

            final estimateQuery = (selectedHome != null &&
                    selectedAddress != null)
                ? BookingEstimateQuery(
                    homePublicId: selectedHome.publicId,
                    homeAddressPublicId: selectedAddress.publicId,
                    serviceSlug: service.slug,
                  )
                : null;

            final estimateAsync = estimateQuery != null
                ? ref.watch(bookingEstimateProvider(estimateQuery))
                : null;

            final withinServiceArea = switch (estimateAsync) {
              AsyncData(:final value) => value.withinServiceArea,
              _ => true,
            };

            final disclaimerText =
                (service.safetyDisclaimer?.trim().isNotEmpty ?? false)
                    ? service.safetyDisclaimer!.trim()
                    : 'Untuk kondisi berbahaya seperti api, asap, bau gas kuat, '
                        'atau korsleting aktif, segera menjauh dan hubungi '
                        'layanan darurat setempat (112).';

            final canSubmit = !_submitting &&
                selectedHome != null &&
                selectedAddress != null &&
                withinServiceArea &&
                (!service.isEmergency || _safetyAccepted);

            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  // Info layanan
                  Card(
                    color: service.isEmergency
                        ? const Color(0xFFFDF2F1)
                        : AppColors.sageSoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: service.isEmergency
                            ? AppColors.danger
                            : AppColors.sage,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.white,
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (service.isEmergency ||
                                    service.categoryName != null)
                                  Text(
                                    service.isEmergency
                                        ? 'SOS RUMAH - DARURAT'
                                        : service.categoryName!.toUpperCase(),
                                    style: textTheme.labelSmall?.copyWith(
                                      color: service.isEmergency
                                          ? AppColors.danger
                                          : AppColors.sageDark,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                const SizedBox(height: 2),
                                Text(
                                  service.name,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (service.description != null &&
                                    service.description!.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    service.description!,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ],
                                if (service.basePrice != null) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Tarif dasar: ${formatRupiah(service.basePrice)}'
                                    '${service.pricingUnit != null ? ' / ${service.pricingUnit}' : ''}',
                                    style: textTheme.labelMedium?.copyWith(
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
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Lokasi rumah & alamat
                  Text(
                    'Lokasi Layanan',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  switch (homesAsync) {
                    AsyncLoading() => const Card(
                        child: Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: AppSpacing.sm),
                              Text('Memuat daftar rumah...'),
                            ],
                          ),
                        ),
                      ),
                    AsyncError(:final error) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gagal memuat daftar rumah: $error',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.danger,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              TextButton.icon(
                                onPressed: () => ref.invalidate(homesProvider),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    _ when selectedHome == null => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Belum ada rumah terdaftar.',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Tambahkan rumah dan alamat lengkap terlebih '
                                'dahulu agar biaya kunjungan dapat dihitung.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              OutlinedButton(
                                onPressed: () => context.go('/homes'),
                                child: const Text('Tambah Rumah'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    _ => Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(
                                Icons.home_outlined,
                                color: AppColors.sageDark,
                              ),
                              title: Text(selectedHome.name),
                              subtitle: const Text('Ketuk untuk ganti rumah'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () => _pickHome(homes, selectedHome),
                            ),
                            const Divider(height: 1),
                            if (selectedAddress == null)
                              ListTile(
                                leading: const Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.danger,
                                ),
                                title: const Text(
                                  'Rumah ini belum memiliki alamat.',
                                ),
                                subtitle: const Text(
                                  'Ketuk untuk menambahkan di Rumahku.',
                                ),
                                onTap: () => context.go('/homes'),
                              )
                            else
                              ListTile(
                                leading: const Icon(
                                  Icons.location_on_outlined,
                                  color: AppColors.sageDark,
                                ),
                                title: Text(selectedAddress.label),
                                subtitle: Text(selectedAddress.streetAddress),
                                trailing: selectedHome.addresses.length > 1
                                    ? const Icon(Icons.chevron_right_rounded)
                                    : null,
                                onTap: selectedHome.addresses.length > 1
                                    ? () => _pickAddress(
                                          selectedHome,
                                          selectedAddress,
                                        )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                  },
                  const SizedBox(height: AppSpacing.md),

                  // Estimasi biaya
                  if (estimateAsync != null) ...[
                    Text(
                      'Estimasi Biaya',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    switch (estimateAsync) {
                      AsyncLoading() => const Card(
                          child: Padding(
                            padding: EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                                SizedBox(width: AppSpacing.sm),
                                Text('Menghitung estimasi jarak & tarif...'),
                              ],
                            ),
                          ),
                        ),
                      AsyncError(:final error) => Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Estimasi belum tersedia: $error',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.danger,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                TextButton.icon(
                                  onPressed: () => ref.invalidate(
                                    bookingEstimateProvider(estimateQuery!),
                                  ),
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Hitung ulang'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      AsyncData(value: final estimate) => Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _FeeRow(
                                  label: 'Biaya jasa dasar',
                                  value: formatRupiah(estimate.baseServiceFee),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _FeeRow(
                                  label: 'Biaya kunjungan',
                                  value: formatRupiah(estimate.visitFee),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _FeeRow(
                                  label: 'Jarak teknisi terdekat',
                                  value: estimate.distanceMeters != null
                                      ? formatDistance(estimate.distanceMeters)
                                      : 'Menunggu pencocokan',
                                ),
                                const Divider(height: AppSpacing.lg),
                                _FeeRow(
                                  label: 'Total estimasi',
                                  value: formatRupiah(
                                    estimate.totalEstimatedFee,
                                  ),
                                  emphasize: true,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                if (!estimate.withinServiceArea)
                                  Text(
                                    'Alamat ini berada di luar radius '
                                    'jangkauan layanan saat ini.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.danger,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  )
                                else if (estimate.nearbyTechniciansCount == 0)
                                  Text(
                                    'Belum ada teknisi online terdeteksi di '
                                    'sekitar lokasi, namun pesanan tetap bisa '
                                    'dikirim untuk dicocokkan.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.orangeDark,
                                    ),
                                  )
                                else
                                  Text(
                                    '${estimate.nearbyTechniciansCount} teknisi '
                                    'terverifikasi tersedia di sekitar alamat.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.sageDark,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    },
                    const SizedBox(height: AppSpacing.md),
                  ],

                  // Deskripsi kendala
                  Text(
                    'Detail Kendala',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    controller: _problemController,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      hintText:
                          'Ceritakan gejala kerusakan, lokasi ruangan, atau '
                          'kebutuhan khusus (min. 5 karakter).',
                    ),
                    validator: (value) {
                      final trimmed = value?.trim() ?? '';
                      if (trimmed.length < 5) {
                        return 'Deskripsi kendala minimal 5 karakter.';
                      }
                      return null;
                    },
                  ),

                  // Jadwal opsional untuk reguler
                  if (!service.isEmergency) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.calendar_today_outlined,
                          color: AppColors.sageDark,
                        ),
                        title: const Text('Jadwal Kunjungan (Opsional)'),
                        subtitle: Text(
                          _scheduledAt != null
                              ? formatWitaDateTime(_scheduledAt)
                              : 'Secepatnya / fleksibel',
                        ),
                        trailing: _scheduledAt != null
                            ? IconButton(
                                tooltip: 'Hapus jadwal',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () =>
                                    setState(() => _scheduledAt = null),
                              )
                            : const Icon(Icons.chevron_right_rounded),
                        onTap: _pickSchedule,
                      ),
                    ),
                  ],

                  // Disclaimer SOS wajib
                  if (service.isEmergency) ...[
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      color: const Color(0xFFFDF2F1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.danger),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.sm,
                                AppSpacing.xs,
                                AppSpacing.sm,
                                0,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.warning_amber_rounded,
                                    color: AppColors.danger,
                                    size: 20,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Text(
                                    'Disclaimer Keselamatan SOS',
                                    style: textTheme.titleSmall?.copyWith(
                                      color: AppColors.danger,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Text(
                                disclaimerText,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            CheckboxListTile(
                              value: _safetyAccepted,
                              onChanged: (checked) => setState(
                                () => _safetyAccepted = checked ?? false,
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                              ),
                              title: Text(
                                'Saya memahami risiko dan menyetujui panduan '
                                'keselamatan di atas.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: canSubmit
                        ? () => _submitBooking(
                              service: service,
                              home: selectedHome,
                              address: selectedAddress,
                            )
                        : null,
                    child: _submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : Text(
                            service.isEmergency
                                ? 'Kirim Permintaan SOS'
                                : 'Konfirmasi Pesanan',
                          ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            );
          }(),
      },
    );
  }
}

class _FeeRow extends StatelessWidget {
  const _FeeRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: emphasize
                ? textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  )
                : textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ),
        Text(
          value,
          style: emphasize
              ? textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.sageDark,
                )
              : textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
        ),
      ],
    );
  }
}