import 'package:core/core.dart';
import 'package:design_system/design_system.dart' show SrkHairlineCard;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

const _prDangerSoft = Color(0xFFFDECEA);
const _prDangerDark = Color(0xFF7D1914);
const _prWarnSoft = Color(0xFFFFF3E0);
const _prWarnDark = Color(0xFF8A4B08);
const _prStarColor = Color(0xFFE09F3E);

String _formatSignedAdjustment(int amount) {
  if (amount == 0) return formatRupiah(0);
  final prefix = amount > 0 ? '+' : '-';
  return '$prefix${formatRupiah(amount.abs())}';
}

String _formatShortDateTime(DateTime dt) {
  final local = dt.toLocal();
  final d = local.day.toString().padLeft(2, '0');
  final m = local.month.toString().padLeft(2, '0');
  final h = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$d/$m/${local.year} $h:$min';
}

class BookingPaymentSection extends ConsumerStatefulWidget {
  const BookingPaymentSection({
    super.key,
    required this.booking,
  });

  final BookingModel booking;

  @override
  ConsumerState<BookingPaymentSection> createState() =>
      _BookingPaymentSectionState();
}

class _BookingPaymentSectionState extends ConsumerState<BookingPaymentSection> {
  bool _busy = false;

  Future<void> _fetchInvoiceFallback() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(bookingRepositoryProvider)
          .getInvoice(widget.booking.publicId);
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(widget.booking.publicId));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _initiatePayment({
    required String method,
    String? channel,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final payment =
          await ref.read(bookingRepositoryProvider).initiatePayment(
                widget.booking.publicId,
                method: method,
                paymentChannel: channel,
              );
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(widget.booking.publicId));
      final msg = payment.isCash
          ? 'Metode tunai dipilih. Silakan bayar langsung ke teknisi.'
          : 'Transaksi ${payment.channelLabel} berhasil dibuat.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memproses pembayaran. Silakan coba lagi.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openOnlineChannelSheet() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pilih Channel Pembayaran Online',
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Memilih channel baru akan membatalkan transaksi yang masih menunggu.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      color: AppColors.ink.withValues(alpha: 0.65),
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final ch in gatewayPaymentChannels)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          ch == 'qris'
                              ? Icons.qr_code_2_rounded
                              : ch.endsWith('_va')
                                  ? Icons.account_balance_outlined
                                  : Icons.account_balance_wallet_outlined,
                          color: AppColors.sage,
                        ),
                        title: Text(paymentChannelLabel(ch)),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(ctx).pop(ch),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected != null && mounted) {
      await _initiatePayment(method: 'gateway', channel: selected);
    }
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label disalin.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final invoice = widget.booking.invoice;

    if (invoice == null) {
      return SrkHairlineCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        color: AppColors.white.withValues(alpha: 0.96),
        borderColor: AppColors.border,
        radius: 20,
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Tagihan belum dimuat untuk pesanan ini.',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.ink.withValues(alpha: 0.72),
                ),
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _fetchInvoiceFallback,
              child: Text(_busy ? 'Memuat...' : 'Muat Tagihan'),
            ),
          ],
        ),
      );
    }

    final (badgeBg, badgeFg) = switch (invoice.status) {
      'paid' => (AppColors.sageSoft, AppColors.sage),
      'void' => (_prDangerSoft, _prDangerDark),
      _ => (_prWarnSoft, _prWarnDark),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tagihan & Pembayaran',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      invoice.invoiceNumber,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.ink.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  invoice.statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _InvoiceRow(
            label: 'Biaya layanan',
            value: formatRupiah(invoice.baseServiceFee),
          ),
          _InvoiceRow(
            label: 'Biaya kunjungan',
            value: formatRupiah(invoice.visitFee),
          ),
          if (invoice.adjustmentFee != 0)
            _InvoiceRow(
              label: invoice.adjustmentFee < 0
                  ? 'Diskon / Penyesuaian'
                  : 'Biaya tambahan',
              value: _formatSignedAdjustment(invoice.adjustmentFee),
            ),
          const Divider(height: 18),
          _InvoiceRow(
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
                    ? 'Pesanan selesai tanpa biaya tambahan (lunas otomatis).'
                    : 'Lunas${paid != null ? ' via ${paid.methodLabel} (${paid.channelLabel})' : ''}'
                        '${invoice.paidAt != null ? ' • ${_formatShortDateTime(invoice.paidAt!)}' : ''}'
                        '${paid?.confirmedByType != null ? ' • Dikonfirmasi ${paid!.confirmedByText}' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.sage,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (pending != null && !invoice.isPaid) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _prWarnSoft.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _prWarnDark.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pending.isCash
                        ? 'Menunggu konfirmasi tunai dari teknisi'
                        : 'Menunggu pembayaran ${pending.channelLabel}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _prWarnDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Order: ${pending.externalOrderId}',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.ink.withValues(alpha: 0.72),
                    ),
                  ),
                  if (pending.isCash) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Bayar ${formatRupiah(pending.amount)} langsung ke teknisi. Status berubah menjadi Lunas setelah teknisi mengonfirmasi.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.ink.withValues(alpha: 0.75),
                      ),
                    ),
                  ] else ...[
                    if (pending.isMockProvider) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Gateway berjalan dalam mode simulasi lokal (tanpa penagihan nyata).',
                        style: TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          color: AppColors.ink.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                    if (pending.expiresAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Kedaluwarsa: ${_formatShortDateTime(pending.expiresAt!)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.ink.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (pending.paymentUrl != null &&
                            pending.paymentUrl!.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _copyText(pending.paymentUrl!, 'Tautan bayar'),
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('Salin Tautan'),
                          ),
                        if (pending.snapToken != null &&
                            pending.snapToken!.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () =>
                                _copyText(pending.snapToken!, 'Token bayar'),
                            icon: const Icon(Icons.key_rounded, size: 16),
                            label: const Text('Salin Token'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (invoice.canPay) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy || (pending != null && pending.isCash)
                        ? null
                        : () => _initiatePayment(method: 'cash'),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: Text(
                      pending != null && pending.isCash
                          ? 'Tunai Dipilih'
                          : 'Bayar Tunai',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.sage,
                    ),
                    onPressed: _busy ? null : _openOnlineChannelSheet,
                    icon: const Icon(Icons.qr_code_rounded, size: 18),
                    label: Text(_busy ? 'Memproses...' : 'Bayar Online'),
                  ),
                ),
              ],
            ),
          ],
          if (invoice.payments.length > 1) ...[
            const SizedBox(height: AppSpacing.sm),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text(
                'Riwayat percobaan bayar (${invoice.payments.length})',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink.withValues(alpha: 0.72),
                ),
              ),
              children: [
                for (final p in invoice.payments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${p.externalOrderId} • ${p.methodLabel} (${p.channelLabel})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          p.statusLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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

class BookingReviewSection extends ConsumerStatefulWidget {
  const BookingReviewSection({
    super.key,
    required this.booking,
  });

  final BookingModel booking;

  @override
  ConsumerState<BookingReviewSection> createState() =>
      _BookingReviewSectionState();
}

class _BookingReviewSectionState extends ConsumerState<BookingReviewSection> {
  final TextEditingController _commentController = TextEditingController();
  final Set<String> _selectedTags = {};
  int _rating = 5;
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await ref.read(bookingRepositoryProvider).submitReview(
            widget.booking.publicId,
            rating: _rating,
            comment: _commentController.text,
            tags: _selectedTags.toList(growable: false),
          );
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(widget.booking.publicId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terima kasih! Ulasan Anda tersimpan.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final existing = widget.booking.review;

    if (existing == null && !widget.booking.canReview) {
      return const SizedBox.shrink();
    }

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: AppColors.border,
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            existing != null ? 'Ulasan Anda' : 'Beri Nilai Layanan',
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (existing != null) ...[
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(
                    i <= existing.rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: _prStarColor,
                    size: 22,
                  ),
                const SizedBox(width: 8),
                Text(
                  '${existing.rating} / 5',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            if (existing.tags.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in existing.tags)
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
            if (existing.comment != null &&
                existing.comment!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                existing.comment!,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
              ),
            ],
            if (existing.createdAt != null) ...[
              const SizedBox(height: 6),
              Text(
                _formatShortDateTime(existing.createdAt!),
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.ink.withValues(alpha: 0.55),
                ),
              ),
            ],
          ] else ...[
            Text(
              'Bagaimana pengalaman Anda dengan layanan ini?',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.ink.withValues(alpha: 0.68),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i bintang',
                    onPressed: _submitting
                        ? null
                        : () => setState(() => _rating = i),
                    icon: Icon(
                      i <= _rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: _prStarColor,
                      size: 32,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final tag in reviewTagOptions)
                  FilterChip(
                    label: Text(
                      reviewTagLabel(tag),
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _selectedTags.contains(tag),
                    selectedColor: AppColors.sageSoft,
                    onSelected: _submitting
                        ? null
                        : (selected) {
                            setState(() {
                              if (selected) {
                                _selectedTags.add(tag);
                              } else {
                                _selectedTags.remove(tag);
                              }
                            });
                          },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _commentController,
              maxLength: 1000,
              maxLines: 3,
              enabled: !_submitting,
              decoration: const InputDecoration(
                hintText: 'Tulis komentar opsional tentang hasil kerja...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.sage),
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Mengirim...' : 'Kirim Ulasan'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({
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