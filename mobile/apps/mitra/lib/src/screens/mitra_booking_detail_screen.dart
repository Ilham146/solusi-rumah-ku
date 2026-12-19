import 'dart:async';
import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkAmbientBackdrop,
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkMonogramBadge,
        SrkPressScale;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_booking_payment_review_section.dart';
import '../widgets/mitra_booking_photos_section.dart';
import '../widgets/mitra_ui_helpers.dart';

class MitraBookingDetailScreen extends ConsumerStatefulWidget {
  const MitraBookingDetailScreen({
    super.key,
    required this.bookingPublicId,
  });

  final String bookingPublicId;

  @override
  ConsumerState<MitraBookingDetailScreen> createState() =>
      _MitraBookingDetailScreenState();
}

class _MitraBookingDetailScreenState
    extends ConsumerState<MitraBookingDetailScreen> {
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
        ref.invalidate(mitraBookingDetailProvider(widget.bookingPublicId));
      }
    });
  }

  @override
  void dispose() {
    _reverbSub?.cancel();
    super.dispose();
  }
  bool _updating = false;

  Future<void> _refresh() async {
    ref.invalidate(mitraBookingDetailProvider(widget.bookingPublicId));
    try {
      await ref.read(mitraBookingDetailProvider(widget.bookingPublicId).future);
    } catch (_) {
      // State error ditangani oleh provider saat rebuild.
    }
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showMitraSnackBar(context, '$label disalin.');
  }

  Future<void> _handleTransition(
    MitraBookingModel booking,
    String targetStatus,
  ) async {
    if (_updating) return;

    final result = await showDialog<_StatusUpdateInput>(
      context: context,
      builder: (_) => _StatusUpdateDialog(
        booking: booking,
        targetStatus: targetStatus,
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _updating = true);
    try {
      await ref.read(mitraRepositoryProvider).updateBookingStatus(
            booking.publicId,
            status: targetStatus,
            note: result.note,
            finalFee: result.finalFee,
          );
      ref.invalidate(mitraBookingDetailProvider(widget.bookingPublicId));
      ref.invalidate(mitraBookingsProvider);
      if (targetStatus == 'completed') {
        ref.invalidate(mitraProfileProvider);
      }
      if (!mounted) return;
      showMitraSnackBar(
        context,
        'Status diperbarui menjadi ${bookingStatusLabel(targetStatus)}.',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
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

    final cleaned =
        (name ?? '').replaceAll(RegExp(r'[^a-zA-Z0-9\s-]'), '').trim();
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
    return isEmergency ? 'SO' : 'SR';
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync =
        ref.watch(mitraBookingDetailProvider(widget.bookingPublicId));
    final reverbState = switch (ref.watch(reverbConnectionStateProvider)) {
      AsyncData(:final value) => value,
      _ => ReverbConnectionState.disabled,
    };

    ref.listen(
      mitraBookingEventsProvider(widget.bookingPublicId),
      (previous, next) {
        final event = switch (next) {
          AsyncData(:final value) => value,
          _ => null,
        };
        if (event == null || !mounted) return;
        if (event.event != 'booking.status_changed') return;

        ref.invalidate(mitraBookingDetailProvider(widget.bookingPublicId));
        ref.invalidate(mitraBookingsProvider);
        if (event.data['to_status']?.toString() == 'completed') {
          ref.invalidate(mitraProfileProvider);
        }

        final actorType = event.data['actor_type']?.toString();
        final label = event.data['status_label']?.toString() ?? '';
        if (actorType != 'technician' && label.isNotEmpty) {
          showMitraSnackBar(context, 'Status pesanan diperbarui: $label');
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
            'Detail Pekerjaan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            if (reverbState != ReverbConnectionState.disabled)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Center(child: _MitraDetailLivePill(state: reverbState)),
              ),
            IconButton(
              onPressed: _refresh,
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: _refresh,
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
                  MitraErrorRetryCard(
                    message: error is ApiException
                        ? error.message
                        : 'Gagal memuat detail pekerjaan.',
                    onRetry: _refresh,
                  ),
                ],
              ),
            AsyncData(:final value) => _buildContent(context, value),
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, MitraBookingModel booking) {
    final textTheme = Theme.of(context).textTheme;
    final forwardStatuses = booking.nextAllowedStatuses
        .where((s) => s != 'cancelled')
        .toList(growable: false);
    final canCancel = booking.nextAllowedStatuses.contains('cancelled');
    final coords = booking.serviceLocation;
    final address = booking.address;
    final customer = booking.customer;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      children: [
        SrkFadeSlideIn(
          child: _BookingDetailHero(
            monogram: _serviceMonogram(
              booking.service?.name,
              isEmergency: booking.isEmergency,
            ),
            serviceName: booking.service?.name ?? 'Layanan Rumah',
            subtitle: [
              booking.bookingCode,
              if (booking.service?.categoryName != null)
                booking.service!.categoryName!,
            ].join(' \u2022 '),
            status: booking.status,
            isEmergency: booking.isEmergency,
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
                  'Keluhan & Waktu',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  booking.problemDescription,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.ink,
                    height: 1.45,
                  ),
                ),
                if (booking.scheduledAt != null ||
                    booking.acceptedAt != null ||
                    booking.startedAt != null ||
                    booking.completedAt != null ||
                    booking.cancelledAt != null) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  if (booking.scheduledAt != null)
                    _DetailRow(
                      label: 'Jadwal',
                      value: formatWitaDateTime(booking.scheduledAt),
                    ),
                  if (booking.acceptedAt != null) ...[
                    const SizedBox(height: 6),
                    _DetailRow(
                      label: 'Diterima',
                      value: formatWitaDateTime(booking.acceptedAt),
                    ),
                  ],
                  if (booking.startedAt != null) ...[
                    const SizedBox(height: 6),
                    _DetailRow(
                      label: 'Mulai',
                      value: formatWitaDateTime(booking.startedAt),
                    ),
                  ],
                  if (booking.completedAt != null) ...[
                    const SizedBox(height: 6),
                    _DetailRow(
                      label: 'Selesai',
                      value: formatWitaDateTime(booking.completedAt),
                    ),
                  ],
                  if (booking.cancelledAt != null) ...[
                    const SizedBox(height: 6),
                    _DetailRow(
                      label: 'Dibatalkan',
                      value: formatWitaDateTime(booking.cancelledAt),
                    ),
                  ],
                ],
                if (booking.cancellationReason?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Alasan pembatalan: ${booking.cancellationReason}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.dangerDark,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 90),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MitraSectionHeader(title: 'Pelanggan & Alamat'),
              const SizedBox(height: AppSpacing.sm),
              SrkHairlineCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                color: AppColors.white.withValues(alpha: 0.96),
                borderColor: AppColors.border,
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (coords != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 58,
                          width: double.infinity,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Positioned.fill(
                                child: CustomPaint(
                                  painter: _DetailRouteMotifPainter(),
                                ),
                              ),
                              if (booking.distanceMeters != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.white.withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AppColors.softSage
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    formatDistance(booking.distanceMeters),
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
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (customer != null) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  customer.name ?? '-',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                if (customer.phone?.isNotEmpty == true) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    customer.phone!,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: AppColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (customer.phone?.isNotEmpty == true)
                            _RoundCopyButton(
                              tooltip: 'Salin nomor telepon',
                              icon: Icons.copy_rounded,
                              onPressed: () =>
                                  _copyText(customer.phone!, 'Nomor telepon'),
                            ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(),
                      ),
                    ],
                    if (address != null) ...[
                      if (address.label?.isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            address.label!,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.sageDark,
                            ),
                          ),
                        ),
                      Text(
                        address.streetAddress,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (address.district?.isNotEmpty == true)
                            address.district!,
                          if (address.city?.isNotEmpty == true) address.city!,
                          if (address.province?.isNotEmpty == true)
                            address.province!,
                        ].join(', '),
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ] else
                      const Text('Alamat belum tersedia.'),
                    if (coords != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Titik: ${coords.latitude.toStringAsFixed(6)}, ${coords.longitude.toStringAsFixed(6)}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _RoundCopyButton(
                            tooltip: 'Salin koordinat',
                            icon: Icons.pin_drop_outlined,
                            onPressed: () => _copyText(
                              '${coords.latitude},${coords.longitude}',
                              'Koordinat lokasi',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 130),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MitraSectionHeader(title: 'Rincian Biaya'),
              const SizedBox(height: AppSpacing.sm),
              SrkHairlineCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                color: AppColors.white.withValues(alpha: 0.96),
                borderColor: AppColors.border,
                radius: 20,
                child: Column(
                  children: [
                    _DetailRow(
                      label: 'Biaya Jasa Dasar',
                      value: formatRupiah(booking.baseServiceFee),
                    ),
                    const SizedBox(height: 8),
                    _DetailRow(
                      label: 'Biaya Kunjungan',
                      value: formatRupiah(booking.visitFee),
                    ),
                    if (booking.distanceMeters != null) ...[
                      const SizedBox(height: 8),
                      _DetailRow(
                        label: 'Jarak',
                        value: formatDistance(booking.distanceMeters),
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(),
                    ),
                    _DetailRow(
                      label: 'Total Estimasi',
                      value: formatRupiah(
                        booking.totalEstimatedFee ??
                            (booking.baseServiceFee + booking.visitFee),
                      ),
                      isBold: booking.finalFee == null,
                    ),
                    if (booking.finalFee != null) ...[
                      const SizedBox(height: 8),
                      _DetailRow(
                        label: 'Biaya Akhir',
                        value: formatRupiah(booking.finalFee),
                        isBold: true,
                        valueColor: AppColors.sageDark,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (forwardStatuses.isNotEmpty || canCancel) ...[
          const SizedBox(height: AppSpacing.lg),
          SrkFadeSlideIn(
            delay: const Duration(milliseconds: 170),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MitraSectionHeader(title: 'Perbarui Progres'),
                const SizedBox(height: AppSpacing.sm),
                for (final nextStatus in forwardStatuses) ...[
                  SrkPressScale(
                    child: FilledButton(
                      onPressed: _updating
                          ? null
                          : () => _handleTransition(booking, nextStatus),
                      child: _updating
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : Text(
                              bookingTransitionActionLabel(nextStatus),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (canCancel)
                  SrkPressScale(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.dangerDark,
                        side: BorderSide(
                          color: AppColors.danger.withValues(alpha: 0.5),
                        ),
                        backgroundColor: AppColors.white.withValues(alpha: 0.9),
                      ),
                      onPressed: _updating
                          ? null
                          : () => _handleTransition(booking, 'cancelled'),
                      child: Text(bookingTransitionActionLabel('cancelled')),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (booking.status == 'completed') ...[
          const SizedBox(height: AppSpacing.lg),
          SrkFadeSlideIn(
            delay: const Duration(milliseconds: 165),
            child: MitraBookingPaymentSection(booking: booking),
          ),
          if (booking.review != null) ...[
            const SizedBox(height: AppSpacing.lg),
            SrkFadeSlideIn(
              delay: const Duration(milliseconds: 175),
              child: MitraBookingReviewSection(review: booking.review!),
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 185),
          child: MitraBookingPhotosSection(booking: booking),
        ),
        if (booking.statusHistories.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          SrkFadeSlideIn(
            delay: const Duration(milliseconds: 210),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MitraSectionHeader(title: 'Riwayat Status'),
                const SizedBox(height: AppSpacing.sm),
                SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  color: AppColors.white.withValues(alpha: 0.96),
                  borderColor: AppColors.border,
                  radius: 20,
                  child: Column(
                    children: [
                      for (var i = 0;
                          i < booking.statusHistories.length;
                          i++)
                        _HistoryTimelineItem(
                          history: booking.statusHistories[i],
                          isLast: i == booking.statusHistories.length - 1,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _BookingDetailHero extends StatelessWidget {
  const _BookingDetailHero({
    required this.monogram,
    required this.serviceName,
    required this.subtitle,
    required this.status,
    required this.isEmergency,
  });

  final String monogram;
  final String serviceName;
  final String subtitle;
  final String status;
  final bool isEmergency;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _DetailHeroMotifPainter()),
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
                      code: monogram,
                      size: 44,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      foregroundColor: AppColors.white,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          buildMitraBookingStatusBadge(status),
                          if (isEmergency) const EmergencyBadge(),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  serviceName,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.84),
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

class _DetailHeroMotifPainter extends CustomPainter {
  const _DetailHeroMotifPainter();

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

class _DetailRouteMotifPainter extends CustomPainter {
  const _DetailRouteMotifPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.sageSoft,
    );
    final start = Offset(size.width * 0.10, size.height * 0.68);
    final end = Offset(size.width * 0.90, size.height * 0.34);

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        size.width * 0.36,
        size.height * 0.18,
        size.width * 0.64,
        size.height * 0.88,
        end.dx,
        end.dy,
      );

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.softSage.withValues(alpha: 0.70)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(start, 6.0, Paint()..color = AppColors.warmOrange);
    canvas.drawCircle(end, 6.5, Paint()..color = AppColors.sage);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RoundCopyButton extends StatelessWidget {
  const _RoundCopyButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SrkPressScale(
        child: Material(
          color: AppColors.sageSoft.withValues(alpha: 0.85),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, size: 18, color: AppColors.sageDark),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: textTheme.bodyMedium?.copyWith(
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: valueColor ?? AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _HistoryTimelineItem extends StatelessWidget {
  const _HistoryTimelineItem({
    required this.history,
    required this.isLast,
  });

  final BookingStatusHistoryModel history;
  final bool isLast;

  String _actorLabel(String actorType) {
    return switch (actorType) {
      'customer' => 'Pelanggan',
      'technician' => 'Teknisi',
      'admin' => 'Admin',
      'system' => 'Sistem',
      _ => actorType,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final transition = history.fromStatus != null
        ? '${bookingStatusLabel(history.fromStatus!)} \u2192 ${bookingStatusLabel(history.toStatus)}'
        : bookingStatusLabel(history.toStatus);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                const SizedBox(height: 5),
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: AppColors.sage,
                    shape: BoxShape.circle,
                  ),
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
                    transition,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_actorLabel(history.actorType)} \u2022 ${formatWitaDateTime(history.createdAt)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                  if (history.note?.isNotEmpty == true) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.sageSoft.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        history.note!,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusUpdateInput {
  const _StatusUpdateInput({
    this.note,
    this.finalFee,
  });

  final String? note;
  final int? finalFee;
}

class _StatusUpdateDialog extends StatefulWidget {
  const _StatusUpdateDialog({
    required this.booking,
    required this.targetStatus,
  });

  final MitraBookingModel booking;
  final String targetStatus;

  @override
  State<_StatusUpdateDialog> createState() => _StatusUpdateDialogState();
}

class _StatusUpdateDialogState extends State<_StatusUpdateDialog> {
  final _formKey = GlobalKey<FormState>();
  final _noteCtrl = TextEditingController();
  late final TextEditingController _feeCtrl;

  bool get _isCancel => widget.targetStatus == 'cancelled';
  bool get _isComplete => widget.targetStatus == 'completed';

  @override
  void initState() {
    super.initState();
    final estimated = widget.booking.totalEstimatedFee ??
        (widget.booking.baseServiceFee + widget.booking.visitFee);
    _feeCtrl = TextEditingController(
      text: _isComplete ? '$estimated' : '',
    );
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final note = _noteCtrl.text.trim();
    final rawFee = _feeCtrl.text.trim();
    final finalFee = _isComplete && rawFee.isNotEmpty
        ? int.tryParse(rawFee)
        : null;

    Navigator.of(context).pop(
      _StatusUpdateInput(
        note: note.isEmpty ? null : note,
        finalFee: finalFee,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(bookingTransitionActionLabel(widget.targetStatus)),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isComplete) ...[
              TextFormField(
                controller: _feeCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Biaya Akhir (Rp, Opsional)',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final parsed = int.tryParse(v.trim());
                  if (parsed == null || parsed < 0) {
                    return 'Masukkan nominal rupiah yang valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _noteCtrl,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: _isCancel ? 'Alasan Pembatalan' : 'Catatan (Opsional)',
                alignLabelWithHint: true,
              ),
              validator: (v) {
                if (_isCancel && (v == null || v.trim().isEmpty)) {
                  return 'Alasan pembatalan wajib diisi';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _isCancel ? AppColors.danger : AppColors.sage,
            foregroundColor: AppColors.white,
            minimumSize: const Size(0, 44),
          ),
          onPressed: _confirm,
          child: Text(_isCancel ? 'Batalkan' : 'Konfirmasi'),
        ),
      ],
    );
  }
}

class _MitraDetailLivePill extends StatelessWidget {
  const _MitraDetailLivePill({required this.state});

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
