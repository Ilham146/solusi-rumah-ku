import 'package:core/core.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penawaran Masuk'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: switch (profileAsync) {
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
            ],
          ),
        AsyncData(:final value) when value == null => ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              MitraEmptyStateCard(
                icon: Icons.person_outline,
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
    );
  }

  Widget _buildOffersBody(BuildContext context) {
    final offersAsync = ref.watch(mitraOffersProvider(_selectedStatus));

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.white,
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                for (var i = 0; i < _filters.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(_filters[i].$2),
                    selected: _selectedStatus == _filters[i].$1,
                    onSelected: (_) {
                      setState(() => _selectedStatus = _filters[i].$1);
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        const Divider(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: switch (offersAsync) {
              AsyncLoading() =>
                const Center(child: CircularProgressIndicator()),
              AsyncError(:final error) => ListView(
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
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: value.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) => _OfferCard(
                    offer: value[index],
                    isBusy: _busyOfferId == value[index].publicId,
                    anyBusy: _busyOfferId != null,
                    onAccept: () => _acceptOffer(value[index]),
                    onReject: () => _rejectOffer(value[index]),
                  ),
                ),
            },
          ),
        ),
      ],
    );
  }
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

    return Card(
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
                          ].join(' • '),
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
            if (booking?.isEmergency == true) ...[
              const SizedBox(height: AppSpacing.sm),
              const EmergencyBadge(),
            ],
            if (booking != null && booking.problemDescription.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                booking.problemDescription,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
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
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Area: $areaSummary (alamat lengkap tampil setelah diterima)',
                style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ],
            if (booking?.scheduledAt != null) ...[
              const SizedBox(height: 4),
              Text(
                'Jadwal: ${formatWitaDateTime(booking!.scheduledAt)}',
                style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ],
            if (offer.expiresAt != null && offer.canRespond) ...[
              const SizedBox(height: 4),
              Text(
                'Berakhir: ${formatWitaDateTime(offer.expiresAt)}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.orangeDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (offer.rejectionReason?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Alasan ditolak: ${offer.rejectionReason}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.dangerDark,
                ),
              ),
            ],
            if (offer.canRespond) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: anyBusy ? null : onReject,
                      child: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: anyBusy ? null : onAccept,
                      child: isBusy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Text('Terima'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.sage),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
        ),
      ],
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
            minimumSize: const Size(0, 44),
          ),
          onPressed: () => Navigator.of(context).pop(_reasonCtrl.text.trim()),
          child: const Text('Tolak'),
        ),
      ],
    );
  }
}