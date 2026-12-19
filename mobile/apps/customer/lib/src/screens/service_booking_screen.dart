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

class ServiceBookingScreen extends ConsumerStatefulWidget {
  const ServiceBookingScreen({
    super.key,
    required this.serviceSlug,
    this.initialService,
    this.initialProblem,
  });

  final String serviceSlug;
  final ServiceModel? initialService;
  final String? initialProblem;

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
  void initState() {
    super.initState();
    final prefill = widget.initialProblem?.trim();
    if (prefill != null && prefill.isNotEmpty) {
      _problemController.text = prefill;
    }
  }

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
      backgroundColor: AppColors.canvas,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
            for (final home in homes) ...[
              SrkHairlineCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                color: home.publicId == current.publicId
                    ? AppColors.sageSoft
                    : AppColors.white,
                borderColor: home.publicId == current.publicId
                    ? AppColors.sage
                    : AppColors.border,
                radius: 16,
                onTap: () => Navigator.pop(sheetContext, home),
                child: Row(
                  children: [
                    Icon(
                      home.publicId == current.publicId
                          ? Icons.home_rounded
                          : Icons.home_outlined,
                      color: AppColors.sageDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            home.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            home.addresses.isNotEmpty
                                ? home.addresses.first.streetAddress
                                : 'Belum ada alamat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (home.publicId == current.publicId)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.sage,
                        size: 20,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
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
      backgroundColor: AppColors.canvas,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
            for (final address in home.addresses) ...[
              SrkHairlineCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                color: address == current
                    ? AppColors.sageSoft
                    : AppColors.white,
                borderColor: address == current
                    ? AppColors.sage
                    : AppColors.border,
                radius: 16,
                onTap: () => Navigator.pop(sheetContext, address),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: address == current
                          ? AppColors.sageDark
                          : AppColors.inkMuted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            address.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            address.streetAddress,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (address == current)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.sage,
                        size: 20,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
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
            'Pesan Layanan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: switch (serviceAsync) {
          AsyncLoading() => const Center(
              child: CircularProgressIndicator(
                color: AppColors.sage,
                strokeWidth: 2.5,
              ),
            ),
          AsyncError(:final error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  color: AppColors.white.withValues(alpha: 0.96),
                  borderColor: AppColors.danger.withValues(alpha: 0.35),
                  radius: 20,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Layanan tidak dapat dimuat.',
                        style: textTheme.titleSmall?.copyWith(
                          color: _dangerDark,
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
                        onPressed: () => ref
                            .invalidate(serviceDetailProvider(widget.serviceSlug)),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  ),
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

              final estimateQuery =
                  (selectedHome != null && selectedAddress != null)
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
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  children: [
                    SrkFadeSlideIn(
                      child: _ServiceHeroBanner(service: service),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 45),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _SectionLabel(title: 'Lokasi Layanan'),
                          const SizedBox(height: AppSpacing.sm),
                          switch (homesAsync) {
                            AsyncLoading() => SrkHairlineCard(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                color: AppColors.white.withValues(alpha: 0.96),
                                borderColor: AppColors.border,
                                radius: 18,
                                child: const Row(
                                  children: [
                                    SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.sage,
                                      ),
                                    ),
                                    SizedBox(width: AppSpacing.sm),
                                    Text('Memuat daftar rumah...'),
                                  ],
                                ),
                              ),
                            AsyncError(:final error) => SrkHairlineCard(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                color: AppColors.white.withValues(alpha: 0.96),
                                borderColor:
                                    AppColors.danger.withValues(alpha: 0.35),
                                radius: 18,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Gagal memuat daftar rumah: $error',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: _dangerDark,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    TextButton.icon(
                                      onPressed: () =>
                                          ref.invalidate(homesProvider),
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: const Text('Coba lagi'),
                                    ),
                                  ],
                                ),
                              ),
                            _ when selectedHome == null => SrkHairlineCard(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                color: AppColors.white.withValues(alpha: 0.96),
                                borderColor: AppColors.border,
                                radius: 18,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Belum ada rumah terdaftar.',
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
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
                            _ => SrkHairlineCard(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                color: AppColors.white.withValues(alpha: 0.96),
                                borderColor: AppColors.border,
                                radius: 20,
                                child: Column(
                                  children: [
                                    ListTile(
                                      leading: Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppColors.sageSoft,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: const Icon(
                                          Icons.home_outlined,
                                          color: AppColors.sageDark,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                        selectedHome.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      subtitle: const Text(
                                        'Ketuk untuk ganti rumah',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                      trailing: const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppColors.inkMuted,
                                      ),
                                      onTap: () =>
                                          _pickHome(homes, selectedHome),
                                    ),
                                    const Divider(indent: 16, endIndent: 16),
                                    if (selectedAddress == null)
                                      ListTile(
                                        leading: Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: _dangerSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: const Icon(
                                            Icons.warning_amber_rounded,
                                            color: AppColors.danger,
                                            size: 20,
                                          ),
                                        ),
                                        title: const Text(
                                          'Rumah ini belum memiliki alamat.',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: _dangerDark,
                                          ),
                                        ),
                                        subtitle: const Text(
                                          'Ketuk untuk menambahkan di Rumahku.',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                        onTap: () => context.go('/homes'),
                                      )
                                    else
                                      ListTile(
                                        leading: Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppColors.sageSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: const Icon(
                                            Icons.location_on_outlined,
                                            color: AppColors.sageDark,
                                            size: 20,
                                          ),
                                        ),
                                        title: Text(
                                          selectedAddress.label,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        subtitle: Text(
                                          selectedAddress.streetAddress,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                        trailing:
                                            selectedHome.addresses.length > 1
                                                ? const Icon(
                                                    Icons.chevron_right_rounded,
                                                    color: AppColors.inkMuted,
                                                  )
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
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    if (estimateAsync != null && estimateQuery != null) ...[
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 90),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _SectionLabel(title: 'Estimasi Biaya'),
                            const SizedBox(height: AppSpacing.sm),
                            switch (estimateAsync) {
                              AsyncLoading() => SrkHairlineCard(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  color:
                                      AppColors.white.withValues(alpha: 0.96),
                                  borderColor: AppColors.border,
                                  radius: 20,
                                  child: const Row(
                                    children: [
                                      SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.sage,
                                        ),
                                      ),
                                      SizedBox(width: AppSpacing.sm),
                                      Text('Menghitung estimasi jarak & tarif...'),
                                    ],
                                  ),
                                ),
                              AsyncError(:final error) => SrkHairlineCard(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  color:
                                      AppColors.white.withValues(alpha: 0.96),
                                  borderColor:
                                      AppColors.danger.withValues(alpha: 0.35),
                                  radius: 20,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Estimasi belum tersedia: $error',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: _dangerDark,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      TextButton.icon(
                                        onPressed: () => ref.invalidate(
                                          bookingEstimateProvider(
                                            estimateQuery,
                                          ),
                                        ),
                                        icon: const Icon(Icons.refresh_rounded),
                                        label: const Text('Hitung ulang'),
                                      ),
                                    ],
                                  ),
                                ),
                              AsyncData(value: final estimate) =>
                                SrkHairlineCard(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  color:
                                      AppColors.white.withValues(alpha: 0.96),
                                  borderColor: AppColors.border,
                                  radius: 20,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (estimate.distanceMeters != null) ...[
                                        _EstimateRouteStrip(
                                          distanceLabel: formatDistance(
                                            estimate.distanceMeters,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                      _FeeRow(
                                        label: 'Biaya jasa dasar',
                                        value: formatRupiah(
                                          estimate.baseServiceFee,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      _FeeRow(
                                        label: 'Biaya kunjungan',
                                        value: formatRupiah(estimate.visitFee),
                                      ),
                                      const SizedBox(height: 6),
                                      _FeeRow(
                                        label: 'Jarak teknisi terdekat',
                                        value: estimate.distanceMeters != null
                                            ? formatDistance(
                                                estimate.distanceMeters,
                                              )
                                            : 'Menunggu pencocokan',
                                      ),
                                      const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 12),
                                        child: Divider(),
                                      ),
                                      _FeeRow(
                                        label: 'Total estimasi',
                                        value: formatRupiah(
                                          estimate.totalEstimatedFee,
                                        ),
                                        emphasize: true,
                                      ),
                                      const SizedBox(height: 12),
                                      if (!estimate.withinServiceArea)
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: _dangerSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            'Alamat ini berada di luar radius '
                                            'jangkauan layanan saat ini.',
                                            style: textTheme.bodySmall?.copyWith(
                                              color: _dangerDark,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        )
                                      else if (estimate.nearbyTechniciansCount ==
                                          0)
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppColors.orangeSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            'Belum ada teknisi online terdeteksi di '
                                            'sekitar lokasi, namun pesanan tetap bisa '
                                            'dikirim untuk dicocokkan.',
                                            style: textTheme.bodySmall?.copyWith(
                                              color: AppColors.orangeDark,
                                            ),
                                          ),
                                        )
                                      else
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppColors.sageSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            '${estimate.nearbyTechniciansCount} teknisi '
                                            'terverifikasi tersedia di sekitar alamat.',
                                            style: textTheme.bodySmall?.copyWith(
                                              color: AppColors.sageDark,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            },
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 135),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _SectionLabel(title: 'Detail Kendala'),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _problemController,
                            maxLines: 4,
                            maxLength: 2000,
                            decoration: InputDecoration(
                              fillColor: AppColors.white.withValues(alpha: 0.96),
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
                        ],
                      ),
                    ),

                    if (!service.isEmergency) ...[
                      const SizedBox(height: AppSpacing.sm),
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 165),
                        child: SrkHairlineCard(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          color: AppColors.white.withValues(alpha: 0.96),
                          borderColor: AppColors.border,
                          radius: 18,
                          child: ListTile(
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.sageSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.calendar_today_outlined,
                                color: AppColors.sageDark,
                                size: 19,
                              ),
                            ),
                            title: const Text(
                              'Jadwal Kunjungan (Opsional)',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                            subtitle: Text(
                              _scheduledAt != null
                                  ? formatWitaDateTime(_scheduledAt)
                                  : 'Secepatnya / fleksibel',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                              ),
                            ),
                            trailing: _scheduledAt != null
                                ? IconButton(
                                    tooltip: 'Hapus jadwal',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () =>
                                        setState(() => _scheduledAt = null),
                                  )
                                : const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.inkMuted,
                                  ),
                            onTap: _pickSchedule,
                          ),
                        ),
                      ),
                    ],

                    if (service.isEmergency) ...[
                      const SizedBox(height: AppSpacing.md),
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 175),
                        child: SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          color: _dangerSoft,
                          borderColor: AppColors.danger.withValues(alpha: 0.5),
                          radius: 18,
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
                                        color: _dangerDark,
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
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              CheckboxListTile(
                                activeColor: AppColors.danger,
                                checkColor: AppColors.white,
                                value: _safetyAccepted,
                                onChanged: (checked) => setState(
                                  () => _safetyAccepted = checked ?? false,
                                ),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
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
                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 210),
                      child: SrkPressScale(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: service.isEmergency
                                ? AppColors.danger
                                : AppColors.warmOrange,
                            foregroundColor: service.isEmergency
                                ? AppColors.white
                                : AppColors.ink,
                            disabledBackgroundColor: AppColors.sageSoft,
                            disabledForegroundColor: AppColors.inkMuted,
                          ),
                          onPressed: canSubmit
                              ? () => _submitBooking(
                                    service: service,
                                    home: selectedHome,
                                    address: selectedAddress,
                                  )
                              : null,
                          child: _submitting
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: service.isEmergency
                                        ? AppColors.white
                                        : AppColors.ink,
                                  ),
                                )
                              : Text(
                                  service.isEmergency
                                      ? 'Kirim Permintaan SOS'
                                      : 'Konfirmasi Pesanan',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }(),
        },
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
    );
  }
}

class _ServiceHeroBanner extends StatelessWidget {
  const _ServiceHeroBanner({required this.service});

  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isEmergency = service.isEmergency;
    final bgColor = isEmergency ? _dangerDark : AppColors.sage;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _HeroRingsPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    iconForService(service.slug, isEmergency: isEmergency),
                    color: AppColors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isEmergency || service.categoryName != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isEmergency
                                ? 'SOS RUMAH - DARURAT'
                                : service.categoryName!.toUpperCase(),
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      Text(
                        service.name,
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (service.description != null &&
                          service.description!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          service.description!,
                          style: textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.86),
                            height: 1.4,
                          ),
                        ),
                      ],
                      if (service.basePrice != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Tarif dasar: ${formatRupiah(service.basePrice)}'
                          '${service.pricingUnit != null ? ' / ${service.pricingUnit}' : ''}',
                          style: textTheme.labelMedium?.copyWith(
                            color: isEmergency
                                ? AppColors.white
                                : AppColors.warmOrange,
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
        ],
      ),
    );
  }
}

class _HeroRingsPainter extends CustomPainter {
  const _HeroRingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.28),
      size.shortestSide * 0.48,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.28),
      size.shortestSide * 0.72,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.09)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _EstimateRouteStrip extends StatelessWidget {
  const _EstimateRouteStrip({required this.distanceLabel});

  final String distanceLabel;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 48,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _BookingRoutePainter()),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.softSage.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.near_me_outlined,
                    size: 13,
                    color: AppColors.sage,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    distanceLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.sageDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingRoutePainter extends CustomPainter {
  const _BookingRoutePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.sageSoft,
    );

    final start = Offset(size.width * 0.08, size.height * 0.66);
    final end = Offset(size.width * 0.92, size.height * 0.34);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        size.width * 0.34,
        size.height * 0.14,
        size.width * 0.66,
        size.height * 0.92,
        end.dx,
        end.dy,
      );

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.softSage.withValues(alpha: 0.68)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(start, 5.5, Paint()..color = AppColors.warmOrange);
    canvas.drawCircle(end, 6.0, Paint()..color = AppColors.sage);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
