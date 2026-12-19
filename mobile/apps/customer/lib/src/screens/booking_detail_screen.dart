import 'dart:async';
import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkAmbientBackdrop,
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkMonogramBadge,
        SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/booking_payment_review_section.dart';
import '../widgets/booking_photos_section.dart';
import '../widgets/service_ui_helpers.dart';

const _dangerSoft = Color(0xFFFDECEA);
const _dangerDark = Color(0xFF7D1914);
const _cancelledHero = Color(0xFF8F221C);

class BookingDetailScreen extends ConsumerStatefulWidget {
  const BookingDetailScreen({
    super.key,
    required this.bookingPublicId,
  });

  final String bookingPublicId;

  @override
  ConsumerState<BookingDetailScreen> createState() =>
      _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  StreamSubscription<ReverbEvent>? _reverbSub;

  @override
  void initState() {
    super.initState();
    _reverbSub = ref
        .read(reverbClientProvider)
        .subscribe(ReverbClient.bookingChannel(widget.bookingPublicId))
        .listen((event) {
      if (!mounted) return;
      if (event.event == 'booking.payment_updated' ||
          event.event == '.booking.payment_updated') {
        ref.invalidate(bookingDetailProvider(widget.bookingPublicId));
      }
    });
  }

  @override
  void dispose() {
    _reverbSub?.cancel();
    super.dispose();
  }
  double? _liveTechLat;
  double? _liveTechLng;
  double? _liveTechAccuracyM;
  DateTime? _liveTechUpdatedAt;

  double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }
  bool _cancelling = false;

  Future<void> _confirmCancel(BookingModel booking) async {
    final result = await showDialog<_CancelDecision>(
      context: context,
      builder: (_) => const _CancelReasonDialog(),
    );

    if (result == null || !result.confirmed || !mounted) return;

    setState(() => _cancelling = true);
    try {
      await ref.read(bookingRepositoryProvider).cancelBooking(
            booking.publicId,
            reason: result.reason,
          );
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(booking.publicId));
      ref.invalidate(bookingsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan berhasil dibatalkan.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membatalkan pesanan.')),
      );
    } finally {
      if (mounted) {
        setState(() => _cancelling = false);
      }
    }
  }

  String _initialsFromName(String? raw, {String fallback = 'SR'}) {
    final cleaned = (raw ?? '').replaceAll(RegExp(r'[^a-zA-Z0-9\s-]'), '').trim();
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
    return fallback;
  }

  String _serviceMonogram(String? name, {bool isEmergency = false}) {
    final value = (name ?? '').toLowerCase();
    if (value.contains('listrik') || value.contains('korslet')) return 'EL';
    if (value.contains('pipa') ||
        value.contains('air') ||
        value.contains('pompa')) {
      return 'AP';
    }
    if (RegExp(r'\bac\b').hasMatch(value)) return 'AC';
    if (value.contains('kunci') || value.contains('pintu')) return 'KP';
    if (value.contains('atap') || value.contains('bocor')) return 'AT';
    if (value.contains('bersih') || value.contains('clean')) return 'CL';
    if (value.contains('cat') || value.contains('dinding')) return 'CT';
    if (value.contains('gas') || value.contains('api')) return 'GS';
    if (value.contains('elektronik') || value.contains('kulkas')) return 'EK';

    return _initialsFromName(name, fallback: isEmergency ? 'SO' : 'SR');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final detailAsync =
        ref.watch(bookingDetailProvider(widget.bookingPublicId));
    final reverbState = switch (ref.watch(reverbConnectionStateProvider)) {
      AsyncData(:final value) => value,
      _ => ReverbConnectionState.disabled,
    };

    ref.listen(
      customerBookingEventsProvider(widget.bookingPublicId),
      (previous, next) {
        final event = switch (next) {
          AsyncData(:final value) => value,
          _ => null,
        };
        if (event == null || !mounted) return;

        if (event.event == 'booking.status_changed') {
          ref.invalidate(bookingDetailProvider(widget.bookingPublicId));
          ref.invalidate(bookingsProvider);

          final toStatus = event.data['to_status']?.toString();
          if (toStatus == 'completed' ||
              toStatus == 'cancelled' ||
              toStatus == 'expired') {
            setState(() {
              _liveTechLat = null;
              _liveTechLng = null;
              _liveTechAccuracyM = null;
              _liveTechUpdatedAt = null;
            });
          }

          final actorType = event.data['actor_type']?.toString();
          final label = event.data['status_label']?.toString() ?? '';
          if (actorType != 'customer' && label.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Status pesanan: $label')),
            );
          }
        } else if (event.event == 'technician.location_updated') {
          final lat = _toDouble(event.data['latitude']);
          final lng = _toDouble(event.data['longitude']);
          if (lat == null || lng == null) return;
          final accuracy = _toDouble(event.data['accuracy_m']);
          final recordedAt =
              DateTime.tryParse(event.data['recorded_at']?.toString() ?? '')
                  ?.toLocal();
          setState(() {
            _liveTechLat = lat;
            _liveTechLng = lng;
            _liveTechAccuracyM = accuracy;
            _liveTechUpdatedAt = recordedAt ?? DateTime.now();
          });
        }
      },
    );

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
            'Detail Pesanan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            if (reverbState != ReverbConnectionState.disabled)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: _CustomerDetailLivePill(state: reverbState),
                ),
              ),
          ],
          bottom: (_liveTechLat != null && _liveTechLng != null)
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(44),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _LiveTechLocationBanner(
                      latitude: _liveTechLat!,
                      longitude: _liveTechLng!,
                      accuracyM: _liveTechAccuracyM,
                      updatedAt: _liveTechUpdatedAt,
                    ),
                  ),
                )
              : null,
        ),
        body: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: () async {
            ref.invalidate(bookingDetailProvider(widget.bookingPublicId));
          },
          child: switch (detailAsync) {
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
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    color: AppColors.white.withValues(alpha: 0.96),
                    borderColor: AppColors.danger.withValues(alpha: 0.35),
                    radius: 20,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Gagal memuat detail pesanan',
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
                          onPressed: () => ref.invalidate(
                            bookingDetailProvider(widget.bookingPublicId),
                          ),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            AsyncData(value: final booking) => () {
                final histories =
                    booking.statusHistories.reversed.toList(growable: false);
                final isCancelled = booking.status == 'cancelled';
                final techName = booking.technician?.name ??
                    booking.technician?.businessName ??
                    'Teknisi Mitra';

                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  children: [
                    SrkFadeSlideIn(
                      child: Container(
                        decoration: BoxDecoration(
                          color: isCancelled ? _cancelledHero : AppColors.sage,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          children: [
                            const Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _StatusHeroMotifPainter(),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      SrkMonogramBadge(
                                        code: _serviceMonogram(
                                          booking.service?.name,
                                          isEmergency: booking.isEmergency,
                                        ),
                                        size: 44,
                                        backgroundColor:
                                            Colors.white.withValues(alpha: 0.16),
                                        foregroundColor: AppColors.white,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: bookingStatusBackground(
                                                  booking.status,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                booking.statusLabel,
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                  color:
                                                      bookingStatusForeground(
                                                    booking.status,
                                                  ),
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (booking.isEmergency)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: _dangerSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                                child: Text(
                                                  'SOS',
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: _dangerDark,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    booking.service?.name ?? '-',
                                    style: textTheme.titleLarge?.copyWith(
                                      color: AppColors.white,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      booking.bookingCode,
                                      'Dibuat ${formatWitaDateTime(booking.createdAt)}',
                                    ].join(' \u2022 '),
                                    style: textTheme.bodySmall?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.85),
                                    ),
                                  ),
                                  if (booking.cancellationReason != null &&
                                      booking
                                          .cancellationReason!.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.white.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Alasan pembatalan: ${booking.cancellationReason}',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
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

                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 45),
                      child: SrkHairlineCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        color: AppColors.white.withValues(alpha: 0.96),
                        borderColor: AppColors.border,
                        radius: 20,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Informasi Layanan',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            if (booking.service?.categoryName != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                booking.service!.categoryName!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(),
                            ),
                            Text(
                              'Lokasi',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${booking.home?.name ?? '-'}'
                              '${booking.address?.label != null ? ' (${booking.address!.label})' : ''}',
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            if (booking.address?.streetAddress != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                booking.address!.streetAddress,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ],
                            if (booking.scheduledAt != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.sageSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Jadwal: ${formatWitaDateTime(booking.scheduledAt)}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.sageDark,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(),
                            ),
                            Text(
                              'Deskripsi Kendala',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              booking.problemDescription,
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.ink,
                                height: 1.42,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (booking.technician != null) ...[
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 90),
                        child: SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.white.withValues(alpha: 0.96),
                          borderColor: AppColors.border,
                          radius: 20,
                          child: Row(
                            children: [
                              SrkMonogramBadge(
                                code: _initialsFromName(
                                  techName,
                                  fallback: 'TM',
                                ),
                                size: 44,
                                backgroundColor: AppColors.sageSoft,
                                foregroundColor: AppColors.sageDark,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      techName,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    if (booking.technician!.businessName !=
                                            null &&
                                        booking.technician!.businessName!
                                            .isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        booking.technician!.businessName!,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (booking.technician!.ratingAvg != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.orangeSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 14,
                                        color: AppColors.orangeDark,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        booking.technician!.ratingAvg!
                                            .toStringAsFixed(1),
                                        style: textTheme.labelSmall?.copyWith(
                                          color: AppColors.orangeDark,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 130),
                      child: SrkHairlineCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        color: AppColors.white.withValues(alpha: 0.96),
                        borderColor: AppColors.border,
                        radius: 20,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rincian Biaya',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            if (booking.distanceMeters != null) ...[
                              const SizedBox(height: 12),
                              _DistanceRouteStrip(
                                distanceLabel:
                                    formatDistance(booking.distanceMeters),
                              ),
                            ],
                            const SizedBox(height: 12),
                            _CostLine(
                              label: 'Biaya jasa dasar',
                              value: formatRupiah(booking.baseServiceFee),
                            ),
                            const SizedBox(height: 6),
                            _CostLine(
                              label: 'Biaya kunjungan',
                              value: formatRupiah(booking.visitFee),
                            ),
                            if (booking.distanceMeters != null) ...[
                              const SizedBox(height: 6),
                              _CostLine(
                                label: 'Jarak',
                                value: formatDistance(booking.distanceMeters),
                              ),
                            ],
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(),
                            ),
                            _CostLine(
                              label: booking.finalFee != null
                                  ? 'Total akhir'
                                  : 'Total estimasi',
                              value: formatRupiah(
                                booking.finalFee ?? booking.totalEstimatedFee,
                              ),
                              emphasize: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (booking.status == 'completed') ...[
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 130),
                        child: BookingPaymentSection(booking: booking),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 140),
                        child: BookingReviewSection(booking: booking),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    SrkFadeSlideIn(
                      delay: const Duration(milliseconds: 150),
                      child: BookingPhotosSection(booking: booking),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (histories.isNotEmpty) ...[
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 170),
                        child: SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.white.withValues(alpha: 0.96),
                          borderColor: AppColors.border,
                          radius: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Riwayat Status',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 14),
                              for (var i = 0; i < histories.length; i++)
                                _CustomerTimelineItem(
                                  item: histories[i],
                                  isLast: i == histories.length - 1,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    if (booking.canCancel)
                      SrkFadeSlideIn(
                        delay: const Duration(milliseconds: 210),
                        child: SrkPressScale(
                          child: OutlinedButton.icon(
                            onPressed: _cancelling
                                ? null
                                : () => _confirmCancel(booking),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _dangerDark,
                              backgroundColor:
                                  AppColors.white.withValues(alpha: 0.92),
                              side: BorderSide(
                                color: AppColors.danger.withValues(alpha: 0.5),
                              ),
                            ),
                            icon: _cancelling
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.danger,
                                    ),
                                  )
                                : const Icon(Icons.cancel_outlined),
                            label: const Text('Batalkan Pesanan'),
                          ),
                        ),
                      ),
                  ],
                );
              }(),
          },
        ),
      ),
    );
  }
}

class _StatusHeroMotifPainter extends CustomPainter {
  const _StatusHeroMotifPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.30),
      size.shortestSide * 0.50,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawCircle(
      Offset(size.width * 0.94, size.height * 0.30),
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

class _DistanceRouteStrip extends StatelessWidget {
  const _DistanceRouteStrip({required this.distanceLabel});

  final String distanceLabel;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 46,
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _DetailRoutePainter()),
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
              child: Text(
                distanceLabel,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.sageDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRoutePainter extends CustomPainter {
  const _DetailRoutePainter();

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

class _CustomerTimelineItem extends StatelessWidget {
  const _CustomerTimelineItem({
    required this.item,
    required this.isLast,
  });

  final BookingStatusHistoryModel item;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = bookingStatusForeground(item.toStatus);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Icon(
                  item.toStatus == 'cancelled'
                      ? Icons.cancel_outlined
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: color,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bookingStatusLabel(item.toStatus),
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  if (item.note != null && item.note!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.sageSoft.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        item.note!,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Text(
                    formatWitaDateTime(item.createdAt),
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CostLine extends StatelessWidget {
  const _CostLine({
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

class _CancelDecision {
  const _CancelDecision({required this.confirmed, this.reason});

  final bool confirmed;
  final String? reason;
}

class _CancelReasonDialog extends StatefulWidget {
  const _CancelReasonDialog();

  @override
  State<_CancelReasonDialog> createState() => _CancelReasonDialogState();
}

class _CancelReasonDialogState extends State<_CancelReasonDialog> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Batalkan Pesanan?'),
      content: TextField(
        controller: _reasonController,
        maxLines: 3,
        maxLength: 500,
        decoration: const InputDecoration(
          hintText: 'Alasan pembatalan (opsional)',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            const _CancelDecision(confirmed: false),
          ),
          child: const Text('Kembali'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _CancelDecision(
              confirmed: true,
              reason: _reasonController.text.trim(),
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.white,
            minimumSize: const Size(0, 44),
          ),
          child: const Text('Ya, Batalkan'),
        ),
      ],
    );
  }
}

class _CustomerDetailLivePill extends StatelessWidget {
  const _CustomerDetailLivePill({required this.state});

  final ReverbConnectionState state;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (state) {
      ReverbConnectionState.connected => (AppColors.sage, 'Live'),
      ReverbConnectionState.connecting => (AppColors.warmOrange, 'Sync'),
      ReverbConnectionState.disconnected => (Colors.black45, 'Offline'),
      ReverbConnectionState.disabled => (Colors.transparent, ''),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTechLocationBanner extends StatelessWidget {
  const _LiveTechLocationBanner({
    required this.latitude,
    required this.longitude,
    this.accuracyM,
    this.updatedAt,
  });

  final double latitude;
  final double longitude;
  final double? accuracyM;
  final DateTime? updatedAt;

  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final coords =
        '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
    final accText =
        accuracyM != null ? ' (±${accuracyM!.round()} m)' : '';
    final timeText = updatedAt != null ? _formatClock(updatedAt!) : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.location_on_rounded,
            size: 16,
            color: AppColors.sage,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Lokasi teknisi: $coords$accText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
          if (timeText.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(
              timeText,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.black54,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
