import 'package:core/core.dart';
import 'package:design_system/design_system.dart' show SrkHairlineCard;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'mitra_ui_helpers.dart';

const _mprDangerSoft = Color(0xFFFDECEA);
const _mprDangerDark = Color(0xFF7D1914);
const _mprWarnSoft = Color(0xFFFFF3E0);
const _mprWarnDark = Color(0xFF8A4B08);
const _mprStarColor = Color(0xFFE09F3E);

String _mFormatSignedAdjustment(int amount) {
  if (amount == 0) return formatRupiah(0);
  final prefix = amount > 0 ? '+' : '-';
  return '$prefix${formatRupiah(amount.abs())}';
}

String _mFormatShortDateTime(DateTime dt) {
  final local = dt.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final h = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$d/$m/${local.year} $h:$min';
}

class MitraBookingPaymentSection extends ConsumerStatefulWidget {
  const MitraBookingPaymentSection({
    super.key,
    required this.booking,
  });

  final MitraBookingModel booking;

  @override
  ConsumerState<MitraBookingPaymentSection> createState() =>
      _MitraBookingPaymentSectionState();
}

class _MitraBookingPaymentSectionState
    extends ConsumerState<MitraBookingPaymentSection> {
  bool _busy = false;

  Future<void> _fetchInvoiceFallback() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(mitraRepositoryProvider)
          .getBookingInvoice(widget.booking.publicId);
      if (!mounted) return;
      ref.invalidate(mitraBookingDetailProvider(widget.booking.publicId));
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmCash(BookingPaymentModel payment) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Tunai Diterima?'),
        content: Text(
          'Pastikan Anda sudah menerima ${formatRupiah(payment.amount)} dari pelanggan. '
          'Setelah dikonfirmasi, tagihan akan ditandai Lunas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.sage),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Sudah Diterima'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(mitraRepositoryProvider).confirmCashPayment(
            widget.booking.publicId,
            payment.publicId,
          );
      if (!mounted) return;
      ref.invalidate(mitraBookingDetailProvider(widget.booking.publicId));
      showMitraSnackBar(context, 'Pembayaran tunai dikonfirmasi lunas.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = widget.booking.invoice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const MitraSectionHeader(title: 'Tagihan & Pembayaran'),
        const SizedBox(height: AppSpacing.xs),
        if (invoice == null)
          SrkHairlineCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            color: AppColors.white.withValues(alpha: 0.96),
            borderColor: AppColors.border,
            radius: 20,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Tagihan belum dimuat.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : _fetchInvoiceFallback,
                  child: Text(_busy ? 'Memuat...' : 'Muat Tagihan'),
                ),
              ],
            ),
          )
        else
          _buildInvoiceCard(context, invoice),
      ],
    );
  }

  Widget _buildInvoiceCard(BuildContext context, BookingInvoiceModel invoice) {
    final (badgeBg, badgeFg) = switch (invoice.status) {
      'paid' => (AppColors.sageSoft, AppColors.sage),
      'void' => (_mprDangerSoft, _mprDangerDark),
      _ => (_mprWarnSoft, _mprWarnDark),
    };
    final pending = invoice.latestPendingPayment;
    final paid = invoice.latestPaidPayment;

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: AppColors.border,
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  invoice.invoiceNumber,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.ink,
                  ),
                ),
              ),
              MitraStatusBadge(
                label: invoice.statusLabel,
                backgroundColor: badgeBg,
                foregroundColor: badgeFg,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _MitraInvoiceRow(
            label: 'Biaya layanan',
            value: formatRupiah(invoice.baseServiceFee),
          ),
          _MitraInvoiceRow(
            label: 'Biaya kunjungan',
            value: formatRupiah(invoice.visitFee),
          ),
          if (invoice.adjustmentFee != 0)
            _MitraInvoiceRow(
              label: invoice.adjustmentFee < 0
                  ? 'Diskon / Penyesuaian'
                  : 'Biaya tambahan',
              value: _mFormatSignedAdjustment(invoice.adjustmentFee),
            ),
          const Divider(height: 18),
          _MitraInvoiceRow(
            label: 'Total tagihan',
            value: formatRupiah(invoice.totalAmount),
            bold: true,
          ),
          if (invoice.isPaid) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.sageSoft.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                invoice.totalAmount == 0
                    ? 'Selesai tanpa tagihan (lunas otomatis).'
                    : 'Lunas${paid != null ? ' via ${paid.methodLabel} (${paid.channelLabel})' : ''}'
                        '${invoice.paidAt != null ? ' • ${_mFormatShortDateTime(invoice.paidAt!)}' : ''}'
                        '${paid?.confirmedByType != null ? ' • Konfirmasi: ${paid!.confirmedByText}' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.sage,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else if (pending != null) ...[
            const SizedBox(height: AppSpacing.sm),
            if (pending.isCash)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Pelanggan memilih pembayaran Tunai (${pending.externalOrderId}). '
                    'Konfirmasi setelah uang diterima.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.ink.withValues(alpha: 0.76),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.sage,
                    ),
                    onPressed: _busy ? null : () => _confirmCash(pending),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: Text(
                      _busy ? 'Memproses...' : 'Konfirmasi Tunai Diterima',
                    ),
                  ),
                ],
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _mprWarnSoft.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Menunggu pembayaran online pelanggan (${pending.channelLabel}) • ${pending.externalOrderId}.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: _mprWarnDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ] else if (invoice.canPay) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Menunggu pelanggan memilih metode pembayaran (Tunai / Online).',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.ink.withValues(alpha: 0.68),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class MitraBookingReviewSection extends StatelessWidget {
  const MitraBookingReviewSection({
    super.key,
    required this.review,
  });

  final BookingReviewModel review;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const MitraSectionHeader(title: 'Ulasan Pelanggan'),
        const SizedBox(height: AppSpacing.xs),
        SrkHairlineCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          color: AppColors.white.withValues(alpha: 0.96),
          borderColor: AppColors.border,
          radius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(
                      i <= review.rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: _mprStarColor,
                      size: 20,
                    ),
                  const SizedBox(width: 8),
                  Text(
                    '${review.rating} / 5',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (!review.isVisible) ...[
                    const SizedBox(width: 8),
                    const MitraStatusBadge(
                      label: 'Disembunyikan',
                      backgroundColor: _mprDangerSoft,
                      foregroundColor: _mprDangerDark,
                    ),
                  ],
                ],
              ),
              if (review.tags.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in review.tags)
                      Chip(
                        label: Text(
                          reviewTagLabel(tag),
                          style: const TextStyle(fontSize: 11),
                        ),
                        backgroundColor: AppColors.sageSoft,
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
              if (review.comment != null &&
                  review.comment!.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  review.comment!,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (review.createdAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  _mFormatShortDateTime(review.createdAt!),
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.ink.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MitraInvoiceRow extends StatelessWidget {
  const _MitraInvoiceRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 14 : 13,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      color: AppColors.ink.withValues(alpha: bold ? 1 : 0.78),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}