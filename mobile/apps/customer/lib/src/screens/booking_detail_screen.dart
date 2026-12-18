import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final detailAsync =
        ref.watch(bookingDetailProvider(widget.bookingPublicId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pesanan'),
      ),
      body: switch (detailAsync) {
        AsyncLoading() => const Center(child: CircularProgressIndicator()),
        AsyncError(:final error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Gagal memuat detail pesanan',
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
                    onPressed: () => ref.invalidate(
                      bookingDetailProvider(widget.bookingPublicId),
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        AsyncData(value: final booking) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(bookingDetailProvider(widget.bookingPublicId));
            },
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                // Header status
                Card(
                  color: bookingStatusBackground(booking.status),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                booking.bookingCode,
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.inkMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (booking.isEmergency)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.danger),
                                ),
                                child: Text(
                                  'SOS',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          booking.statusLabel,
                          style: textTheme.titleLarge?.copyWith(
                            color: bookingStatusForeground(booking.status),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Dibuat ${formatWitaDateTime(booking.createdAt)}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                        ),
                        if (booking.cancellationReason != null &&
                            booking.cancellationReason!.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Alasan pembatalan: ${booking.cancellationReason}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Layanan & lokasi
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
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
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          booking.service?.name ?? '-',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        if (booking.service?.categoryName != null)
                          Text(
                            booking.service!.categoryName!,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        const Divider(height: AppSpacing.lg),
                        Text(
                          'Lokasi',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${booking.home?.name ?? '-'}'
                          '${booking.address?.label != null ? ' (${booking.address!.label})' : ''}',
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        if (booking.address?.streetAddress != null)
                          Text(
                            booking.address!.streetAddress,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        if (booking.scheduledAt != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Jadwal: ${formatWitaDateTime(booking.scheduledAt)}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.sageDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const Divider(height: AppSpacing.lg),
                        Text(
                          'Deskripsi Kendala',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          booking.problemDescription,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Teknisi (jika sudah assigned)
                if (booking.technician != null) ...[
                  Card(
                    child: ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.sageSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          color: AppColors.sageDark,
                        ),
                      ),
                      title: Text(
                        booking.technician!.name ??
                            booking.technician!.businessName ??
                            'Teknisi Mitra',
                      ),
                      subtitle: Text(
                        [
                          if (booking.technician!.businessName != null &&
                              booking.technician!.businessName!.isNotEmpty)
                            booking.technician!.businessName!,
                          if (booking.technician!.ratingAvg != null)
                            'Rating ${booking.technician!.ratingAvg!.toStringAsFixed(1)}',
                        ].join(' - '),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Rincian biaya
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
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
                        const SizedBox(height: AppSpacing.sm),
                        _CostLine(
                          label: 'Biaya jasa dasar',
                          value: formatRupiah(booking.baseServiceFee),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _CostLine(
                          label: 'Biaya kunjungan',
                          value: formatRupiah(booking.visitFee),
                        ),
                        if (booking.distanceMeters != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          _CostLine(
                            label: 'Jarak',
                            value: formatDistance(booking.distanceMeters),
                          ),
                        ],
                        const Divider(height: AppSpacing.lg),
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

                // Riwayat status
                if (booking.statusHistories.isNotEmpty) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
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
                          const SizedBox(height: AppSpacing.sm),
                          for (final item in booking.statusHistories.reversed)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    item.toStatus == 'cancelled'
                                        ? Icons.cancel_outlined
                                        : Icons.check_circle_outline_rounded,
                                    size: 18,
                                    color:
                                        bookingStatusForeground(item.toStatus),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          bookingStatusLabel(item.toStatus),
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        if (item.note != null &&
                                            item.note!.isNotEmpty)
                                          Text(
                                            item.note!,
                                            style: textTheme.bodySmall?.copyWith(
                                              color: AppColors.inkMuted,
                                            ),
                                          ),
                                        Text(
                                          formatWitaDateTime(item.createdAt),
                                          style: textTheme.labelSmall?.copyWith(
                                            color: AppColors.inkMuted,
                                          ),
                                        ),
                                      ],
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

                if (booking.canCancel)
                  OutlinedButton.icon(
                    onPressed:
                        _cancelling ? null : () => _confirmCancel(booking),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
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
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
      },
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
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: const Text('Ya, Batalkan'),
        ),
      ],
    );
  }
}