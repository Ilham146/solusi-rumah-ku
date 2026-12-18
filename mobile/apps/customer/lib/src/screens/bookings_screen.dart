import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkAmbientBackdrop,
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkMonogramBadge,
        SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

const _dangerSoft = Color(0xFFFDECEA);
const _dangerDark = Color(0xFF7D1914);

class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});

  @override
  ConsumerState<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends ConsumerState<BookingsScreen> {
  static const _filters = <(String?, String)>[
    (null, 'Semua'),
    ('pending', 'Menunggu'),
    ('offering', 'Mencari'),
    ('accepted', 'Diterima'),
    ('in_progress', 'Dikerjakan'),
    ('completed', 'Selesai'),
    ('cancelled', 'Dibatalkan'),
  ];

  String? _selectedStatus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final filter = BookingListFilter(status: _selectedStatus);
    final bookingsAsync = ref.watch(bookingsProvider(filter));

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
            'Pesanan Saya',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Tooltip(
                message: 'Pesan layanan baru',
                child: SrkPressScale(
                  child: Material(
                    color: AppColors.white.withValues(alpha: 0.92),
                    shape: const CircleBorder(
                      side: BorderSide(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/services'),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.add_rounded,
                          size: 20,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Column(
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
                    _BookingFilterPill(
                      label: _filters[i].$2,
                      selected: _selectedStatus == _filters[i].$1,
                      onTap: () =>
                          setState(() => _selectedStatus = _filters[i].$1),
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
                onRefresh: () async {
                  ref.invalidate(bookingsProvider(filter));
                },
                child: switch (bookingsAsync) {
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
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.white.withValues(alpha: 0.96),
                          borderColor: AppColors.danger.withValues(alpha: 0.35),
                          radius: 18,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gagal memuat daftar pesanan',
                                style: textTheme.titleSmall?.copyWith(
                                  color: _dangerDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                error.toString(),
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    ref.invalidate(bookingsProvider(filter)),
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  AsyncData(:final value) when value.items.isEmpty => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      children: [
                        SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          color: AppColors.white.withValues(alpha: 0.96),
                          borderColor: AppColors.border,
                          radius: 22,
                          child: Column(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: const BoxDecoration(
                                  color: AppColors.sageSoft,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 26,
                                  color: AppColors.sage,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Belum ada pesanan',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Pilih layanan Makassar untuk membuat pesanan '
                                'teknisi terverifikasi.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              SrkPressScale(
                                child: FilledButton(
                                  onPressed: () => context.push('/services'),
                                  child: const Text('Jelajahi Layanan'),
                                ),
                              ),
                            ],
                          ),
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
                      itemCount: value.items.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm + 2),
                      itemBuilder: (context, index) {
                        final booking = value.items[index];
                        return SrkFadeSlideIn(
                          delay: Duration(
                            milliseconds: (index.clamp(0, 6)) * 32,
                          ),
                          child: _BookingCard(
                            booking: booking,
                            onTap: () =>
                                context.push('/bookings/${booking.publicId}'),
                          ),
                        );
                      },
                    ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingFilterPill extends StatelessWidget {
  const _BookingFilterPill({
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.onTap,
  });

  final BookingModel booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final statusColor = bookingStatusForeground(booking.status);
    final statusBg = bookingStatusBackground(booking.status);

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: booking.isEmergency
          ? AppColors.danger.withValues(alpha: 0.35)
          : AppColors.border,
      radius: 20,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SrkMonogramBadge(
                code: _serviceMonogram(
                  booking.service?.name,
                  isEmergency: booking.isEmergency,
                ),
                size: 42,
                backgroundColor:
                    booking.isEmergency ? _dangerSoft : AppColors.sageSoft,
                foregroundColor:
                    booking.isEmergency ? _dangerDark : AppColors.sage,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.service?.name ?? 'Layanan',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      booking.bookingCode,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  booking.statusLabel,
                  style: textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (booking.isEmergency) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _dangerSoft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                'SOS Darurat',
                style: textTheme.labelSmall?.copyWith(
                  color: _dangerDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          if (booking.address != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: AppColors.softSage,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [
                      if (booking.home?.name.isNotEmpty == true)
                        booking.home!.name,
                      booking.address!.streetAddress,
                    ].join(' - '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatWitaDateTime(booking.createdAt),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.inkMuted,
                  ),
                ),
              ),
              Text(
                formatRupiah(booking.finalFee ?? booking.totalEstimatedFee),
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.sageDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.inkMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
