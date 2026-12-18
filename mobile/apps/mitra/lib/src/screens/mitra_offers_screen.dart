import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkFadeSlideIn, SrkHairlineCard, SrkMonogramBadge, SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

class MitraOffersScreen extends ConsumerStatefulWidget {
  const MitraOffersScreen({super.key});

  @override
  ConsumerState<MitraOffersScreen> createState() => _MitraOffersScreenState();
}

class _MitraOffersScreenState extends ConsumerState<MitraOffersScreen> {
  static const _filters = <(String, String)>[
    ('sent', 'Aktif'),
    ('accepted', 'Diterima'),
    ('rejected', 'Ditolak'),
    ('expired', 'Kedaluwarsa'),
    ('all', 'Semua'),
  ];

  String _selectedStatus = 'sent';
  String? _busyOfferId;

  Future<void> _refresh() async {
    ref.invalidate(mitraProfileProvider);
    ref.invalidate(mitraOffersProvider(_selectedStatus));
    try {
      final profile = await ref.read(mitraProfileProvider.future);
      if (profile != null) {
        await ref.read(mitraOffersProvider(_selectedStatus).future);
      }
    } catch (_) {
      // State error ditangani oleh provider saat rebuild.
    }
  }

  Future<void> _acceptOffer(MitraOfferModel offer) async {
    if (_busyOfferId != null) return;
    setState(() => _busyOfferId = offer.publicId);
    try {
      final booking =
          await ref.read(mitraRepositoryProvider).acceptOffer(offer.publicId);
      ref.invalidate(mitraOffersProvider);
      ref.invalidate(mitraBookingsProvider);
      if (!mounted) return;
      showMitraSnackBar(
        context,
        'Penawaran diterima (${booking.bookingCode}).',
      );
      context.push('/bookings/${booking.publicId}');
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busyOfferId = null);
    }
  }

  Future<void> _rejectOffer(MitraOfferModel offer) async {
    if (_busyOfferId != null) return;
    final reason = await showDialog<String?>(
      context: context,
      builder: (_) => const _RejectOfferDialog(),
    );
    if (reason == null || !mounted) return;

    setState(() => _busyOfferId = offer.publicId);
    try {
      await ref.read(mitraRepositoryProvider).rejectOffer(
            offer.publicId,
            reason: reason.isEmpty ? null : reason,
          );
      ref.invalidate(mitraOffersProvider);
      if (!mounted) return;
      showMitraSnackBar(context, 'Penawaran berhasil ditolak.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busyOfferId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(mitraProfileProvider);
    final reverbState = switch (ref.watch(reverbConnectionStateProvider)) {
      AsyncData(:final value) => value,
      _ => ReverbConnectionState.disabled,
    };
    final profilePublicId = switch (profileAsync) {
      AsyncData(:final value) => value?.publicId,
      _ => null,
    };

    if (profilePublicId != null) {
      ref.listen(mitraOfferEventsProvider(profilePublicId), (previous, next) {
        final event = switch (next) {
          AsyncData(:final value) => value,
          _ => null,
        };
        if (event == null || !mounted) return;
        if (event.event == 'offer.created' || event.event == 'offer.updated') {
          ref.invalidate(mitraOffersProvider);
          if (event.event == 'offer.created') {
            final code = event.data['booking_code']?.toString() ?? '';
            final isSos = event.data['is_emergency'] == true;
            final prefix = isSos ? 'Penawaran SOS baru' : 'Penawaran baru';
            showMitraSnackBar(
              context,
              code.isNotEmpty ? '$prefix: $code' : '$prefix masuk.',
            );
          }
        }
      });
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: SrkFadeSlideIn(
                child: _OffersTopBar(onRefresh: _refresh),
              ),
            ),
            if (reverbState != ReverbConnectionState.disabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _OffersLivePill(state: reverbState),
                ),
              ),
            Expanded(
              child: switch (profileAsync) {
                AsyncLoading() => const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.sage,
                      strokeWidth: 2.5,
                    ),
                  ),
                AsyncError(:final error) => RefreshIndicator(
                    color: AppColors.sage,
                    backgroundColor: AppColors.white,
                    onRefresh: _refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      children: [
                        MitraErrorRetryCard(
                          message: error is ApiException
                              ? error.message
                              : 'Gagal memuat profil mitra.',
                          onRetry: _refresh,
                        ),
                      ],
                    ),
                  ),
                AsyncData(:final value) when value == null => ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      MitraEmptyStateCard(
                        icon: Icons.person_outline_rounded,
                        title: 'Profil Mitra Belum Ada',
                        message:
                            'Daftarkan profil mitra di Beranda untuk mulai menerima penawaran pekerjaan.',
                        actionLabel: 'Ke Beranda',
                        onAction: () => context.go('/home'),
                      ),
                    ],
                  ),
                AsyncData() => _buildOffersBody(context),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOffersBody(BuildContext context) {
    final offersAsync = ref.watch(mitraOffersProvider(_selectedStatus));

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
          child: Row(
            children: [
              for (var i = 0; i < _filters.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _StatusFilterPill(
                  label: _filters[i].$2,
                  selected: _selectedStatus == _filters[i].$1,
                  onTap: () => setState(() => _selectedStatus = _filters[i].$1),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.sage,
            backgroundColor: AppColors.white,
            onRefresh: _refresh,
            child: switch (offersAsync) {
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
                          : 'Gagal memuat daftar penawaran.',
                      onRetry: () =>
                          ref.invalidate(mitraOffersProvider(_selectedStatus)),
                    ),
                  ],
                ),
              AsyncData(:final value) when value.isEmpty => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: const [
                    MitraEmptyStateCard(
                      icon: Icons.inbox_outlined,
                      title: 'Belum Ada Penawaran',
                      message:
                          'Belum ada penawaran pada filter ini. Pastikan status Online, keahlian, dan lokasi kerja sudah aktif.',
                    ),
                  ],
                ),
              AsyncData(:final value) => ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  itemCount: value.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm + 4),
                  itemBuilder: (context, index) {
                    final offer = value[index];
                    return SrkFadeSlideIn(
                      delay: Duration(milliseconds: (index.clamp(0, 6)) * 35),
                      child: _OfferCard(
                        offer: offer,
                        isBusy: _busyOfferId == offer.publicId,
                        anyBusy: _busyOfferId != null,
                        onAccept: () => _acceptOffer(offer),
                        onReject: () => _rejectOffer(offer),
                      ),
                    );
                  },
                ),
            },
          ),
        ),
      ],
    );
  }
}

class _OffersTopBar extends StatelessWidget {
  const _OffersTopBar({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Penawaran Masuk',
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Permintaan layanan di area kerjamu.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Tooltip(
          message: 'Muat ulang',
          child: SrkPressScale(
            child: Material(
              color: AppColors.white.withValues(alpha: 0.92),
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onRefresh,
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.refresh_rounded,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusFilterPill extends StatelessWidget {
  const _StatusFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SrkPressScale(
      child: Material(
        color: selected
            ? AppColors.sage
            : AppColors.white.withValues(alpha: 0.92),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: selected ? AppColors.sage : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.white : AppColors.inkMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _serviceMonogramFromName(String? name, {bool isEmergency = false}) {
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

  final cleaned = (name ?? '').replaceAll(RegExp(r'[^a-zA-Z0-9\s-]'), '').trim();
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

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.isBusy,
    required this.anyBusy,
    required this.onAccept,
    required this.onReject,
  });

  final MitraOfferModel offer;
  final bool isBusy;
  final bool anyBusy;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final booking = offer.booking;
    final areaSummary = booking?.area?.summary ?? '';
    final isEmergency = booking?.isEmergency == true;

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: isEmergency
          ? AppColors.danger.withValues(alpha: 0.35)
          : AppColors.border,
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SrkMonogramBadge(
                code: _serviceMonogramFromName(
                  booking?.service?.name,
                  isEmergency: isEmergency,
                ),
                size: 42,
                backgroundColor:
                    isEmergency ? AppColors.dangerSoft : AppColors.sageSoft,
                foregroundColor:
                    isEmergency ? AppColors.dangerDark : AppColors.sage,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking?.service?.name ?? 'Layanan Rumah',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    if (booking != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        [
                          booking.bookingCode,
                          if (booking.service?.categoryName != null)
                            booking.service!.categoryName!,
                        ].join(' \u2022 '),
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              buildOfferStatusBadge(offer.status, offer.statusLabel),
            ],
          ),
          if (isEmergency) ...[
            const SizedBox(height: 10),
            const EmergencyBadge(),
          ],
          if (offer.canRespond) ...[
            const SizedBox(height: 12),
            _OfferRouteStrip(
              distanceLabel: formatDistance(offer.distanceMeters),
            ),
          ],
          if (booking != null && booking.problemDescription.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              booking.problemDescription,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.ink,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!offer.canRespond)
                _OfferInfoPill(
                  icon: Icons.near_me_outlined,
                  label: formatDistance(offer.distanceMeters),
                ),
              if (booking != null)
                _OfferInfoPill(
                  icon: Icons.payments_outlined,
                  label: 'Jasa ${formatRupiah(booking.baseServiceFee)}',
                ),
              if (offer.offeredVisitFee != null)
                _OfferInfoPill(
                  icon: Icons.directions_bike_outlined,
                  label: 'Kunjungan ${formatRupiah(offer.offeredVisitFee)}',
                ),
            ],
          ),
          if (areaSummary.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: AppColors.softSage,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Area: $areaSummary (alamat lengkap tampil setelah diterima)',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (booking?.scheduledAt != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.event_note_outlined,
                  size: 15,
                  color: AppColors.softSage,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Jadwal: ${formatWitaDateTime(booking!.scheduledAt)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (offer.expiresAt != null && offer.canRespond) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.orangeSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.schedule_outlined,
                    size: 14,
                    color: AppColors.orange,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Berakhir: ${formatWitaDateTime(offer.expiresAt)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.orangeDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (offer.rejectionReason?.isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Alasan ditolak: ${offer.rejectionReason}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.dangerDark,
                ),
              ),
            ),
          ],
          if (offer.canRespond) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: SrkPressScale(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ink,
                        side: const BorderSide(color: AppColors.border),
                      ),
                      onPressed: anyBusy ? null : onReject,
                      child: const Text('Tolak'),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: SrkPressScale(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.warmOrange,
                        foregroundColor: AppColors.ink,
                        disabledBackgroundColor: AppColors.sageSoft,
                        disabledForegroundColor: AppColors.inkMuted,
                      ),
                      onPressed: anyBusy ? null : onAccept,
                      child: isBusy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.ink,
                              ),
                            )
                          : const Text(
                              'Terima',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OfferRouteStrip extends StatelessWidget {
  const _OfferRouteStrip({required this.distanceLabel});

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
              child: CustomPaint(painter: _OfferRouteMotifPainter()),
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

class _OfferRouteMotifPainter extends CustomPainter {
  const _OfferRouteMotifPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppColors.sageSoft,
    );

    final start = Offset(size.width * 0.08, size.height * 0.65);
    final end = Offset(size.width * 0.92, size.height * 0.35);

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

class _OfferInfoPill extends StatelessWidget {
  const _OfferInfoPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.sageSoft.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.sage),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.sageDark,
                ),
          ),
        ],
      ),
    );
  }
}

class _RejectOfferDialog extends StatefulWidget {
  const _RejectOfferDialog();

  @override
  State<_RejectOfferDialog> createState() => _RejectOfferDialogState();
}

class _RejectOfferDialogState extends State<_RejectOfferDialog> {
  final _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Tolak Penawaran?'),
      content: TextField(
        controller: _reasonCtrl,
        maxLength: 500,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Alasan (Opsional)',
          hintText: 'Contoh: Sedang menangani pekerjaan lain',
          alignLabelWithHint: true,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.white,
            minimumSize: const Size(0, 44),
          ),
          onPressed: () => Navigator.of(context).pop(_reasonCtrl.text.trim()),
          child: const Text('Tolak'),
        ),
      ],
    );
  }
}

class _OffersLivePill extends StatelessWidget {
  const _OffersLivePill({required this.state});

  final ReverbConnectionState state;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (state) {
      ReverbConnectionState.connected => (AppColors.sage, 'Live'),
      ReverbConnectionState.connecting => (AppColors.warmOrange, 'Menyambung'),
      ReverbConnectionState.disconnected => (Colors.black45, 'Offline'),
      ReverbConnectionState.disabled => (Colors.transparent, ''),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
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
