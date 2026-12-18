import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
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

  @override
  Widget build(BuildContext context) {
    final detailAsync =
        ref.watch(mitraBookingDetailProvider(widget.bookingPublicId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pekerjaan'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: switch (detailAsync) {
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          AsyncError(:final error) => ListView(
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
                            booking.service?.name ?? 'Layanan Rumah',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              booking.bookingCode,
                              if (booking.service?.categoryName != null)
                                booking.service!.categoryName!,
                            ].join(' • '),
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    buildMitraBookingStatusBadge(booking.status),
                  ],
                ),
                if (booking.isEmergency) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const EmergencyBadge(),
                ],
                const SizedBox(height: AppSpacing.sm),
                Text(
                  booking.problemDescription,
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                ),
                if (booking.scheduledAt != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _DetailRow(
                    label: 'Jadwal',
                    value: formatWitaDateTime(booking.scheduledAt),
                  ),
                ],
                if (booking.acceptedAt != null) ...[
                  const SizedBox(height: 4),
                  _DetailRow(
                    label: 'Diterima',
                    value: formatWitaDateTime(booking.acceptedAt),
                  ),
                ],
                if (booking.startedAt != null) ...[
                  const SizedBox(height: 4),
                  _DetailRow(
                    label: 'Mulai',
                    value: formatWitaDateTime(booking.startedAt),
                  ),
                ],
                if (booking.completedAt != null) ...[
                  const SizedBox(height: 4),
                  _DetailRow(
                    label: 'Selesai',
                    value: formatWitaDateTime(booking.completedAt),
                  ),
                ],
                if (booking.cancelledAt != null) ...[
                  const SizedBox(height: 4),
                  _DetailRow(
                    label: 'Dibatalkan',
                    value: formatWitaDateTime(booking.cancelledAt),
                  ),
                ],
                if (booking.cancellationReason?.isNotEmpty == true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.dangerSoft,
                      borderRadius: BorderRadius.circular(10),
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
        const SizedBox(height: AppSpacing.md),
        const MitraSectionHeader(title: 'Pelanggan & Alamat'),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                        IconButton(
                          tooltip: 'Salin nomor telepon',
                          onPressed: () =>
                              _copyText(customer.phone!, 'Nomor telepon'),
                          icon: const Icon(
                            Icons.copy_outlined,
                            color: AppColors.sage,
                          ),
                        ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                ],
                if (address != null) ...[
                  if (address.label?.isNotEmpty == true)
                    Text(
                      address.label!,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.sageDark,
                      ),
                    ),
                  Text(
                    address.streetAddress,
                    style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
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
                  const SizedBox(height: AppSpacing.sm),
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
                      IconButton(
                        tooltip: 'Salin koordinat',
                        onPressed: () => _copyText(
                          '${coords.latitude},${coords.longitude}',
                          'Koordinat lokasi',
                        ),
                        icon: const Icon(
                          Icons.pin_drop_outlined,
                          color: AppColors.sage,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const MitraSectionHeader(title: 'Rincian Biaya'),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                _DetailRow(
                  label: 'Biaya Jasa Dasar',
                  value: formatRupiah(booking.baseServiceFee),
                ),
                const SizedBox(height: 6),
                _DetailRow(
                  label: 'Biaya Kunjungan',
                  value: formatRupiah(booking.visitFee),
                ),
                if (booking.distanceMeters != null) ...[
                  const SizedBox(height: 6),
                  _DetailRow(
                    label: 'Jarak',
                    value: formatDistance(booking.distanceMeters),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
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
                  const SizedBox(height: 6),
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
        ),
        if (forwardStatuses.isNotEmpty || canCancel) ...[
          const SizedBox(height: AppSpacing.md),
          const MitraSectionHeader(title: 'Perbarui Progres'),
          const SizedBox(height: AppSpacing.sm),
          for (final nextStatus in forwardStatuses) ...[
            FilledButton(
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
                  : Text(bookingTransitionActionLabel(nextStatus)),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (canCancel)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
              ),
              onPressed: _updating
                  ? null
                  : () => _handleTransition(booking, 'cancelled'),
              child: Text(bookingTransitionActionLabel('cancelled')),
            ),
        ],
        if (booking.statusHistories.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const MitraSectionHeader(title: 'Riwayat Status'),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                children: [
                  for (var i = 0; i < booking.statusHistories.length; i++) ...[
                    if (i > 0)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(),
                      ),
                    _HistoryItem(history: booking.statusHistories[i]),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
      ],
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

class _HistoryItem extends StatelessWidget {
  const _HistoryItem({required this.history});

  final BookingStatusHistoryModel history;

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
        ? '${bookingStatusLabel(history.fromStatus!)} → ${bookingStatusLabel(history.toStatus)}'
        : bookingStatusLabel(history.toStatus);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 5),
          child: Icon(Icons.circle, size: 8, color: AppColors.sage),
        ),
        const SizedBox(width: 10),
        Expanded(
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
                '${_actorLabel(history.actorType)} • ${formatWitaDateTime(history.createdAt)}',
                style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
              if (history.note?.isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(
                  history.note!,
                  style: textTheme.bodySmall?.copyWith(color: AppColors.ink),
                ),
              ],
            ],
          ),
        ),
      ],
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
            minimumSize: const Size(0, 44),
          ),
          onPressed: _confirm,
          child: Text(_isCancel ? 'Batalkan' : 'Konfirmasi'),
        ),
      ],
    );
  }
}