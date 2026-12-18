import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkFadeSlideIn, SrkHairlineCard, SrkMonogramBadge, SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

class MitraBookingsScreen extends ConsumerStatefulWidget {
  const MitraBookingsScreen({super.key});

  @override
  ConsumerState<MitraBookingsScreen> createState() =>
      _MitraBookingsScreenState();
}

class _MitraBookingsScreenState extends ConsumerState<MitraBookingsScreen> {
  static const _filters = <(String?, String)>[
    (null, 'Semua'),
    ('accepted', 'Diterima'),
    ('en_route', 'Berangkat'),
    ('arrived', 'Tiba'),
    ('in_progress', 'Dikerjakan'),
    ('completed', 'Selesai'),
    ('cancelled', 'Batal'),
  ];

  String? _selectedStatus;
  int _page = 1;

  MitraBookingListFilter get _currentFilter =>
      MitraBookingListFilter(status: _selectedStatus, page: _page);

  Future<void> _refresh() async {
    ref.invalidate(mitraProfileProvider);
    ref.invalidate(mitraBookingsProvider(_currentFilter));
    try {
      final profile = await ref.read(mitraProfileProvider.future);
      if (profile != null) {
        await ref.read(mitraBookingsProvider(_currentFilter).future);
      }
    } catch (_) {
      // State error ditangani oleh provider saat rebuild.
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(mitraProfileProvider);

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
                child: _BookingsTopBar(onRefresh: _refresh),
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
                            'Daftarkan profil mitra di Beranda untuk mengelola pekerjaan Anda.',
                        actionLabel: 'Ke Beranda',
                        onAction: () => context.go('/home'),
                      ),
                    ],
                  ),
                AsyncData() => _buildBookingsBody(context),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingsBody(BuildContext context) {
    final filter = _currentFilter;
    final bookingsAsync = ref.watch(mitraBookingsProvider(filter));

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
                _BookingFilterPill(
                  label: _filters[i].$2,
                  selected: _selectedStatus == _filters[i].$1,
                  onTap: () => setState(() {
                    _selectedStatus = _filters[i].$1;
                    _page = 1;
                  }),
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
                    MitraErrorRetryCard(
                      message: error is ApiException
                          ? error.message
                          : 'Gagal memuat daftar pekerjaan.',
                      onRetry: () =>
                          ref.invalidate(mitraBookingsProvider(filter)),
                    ),
                  ],
                ),
              AsyncData(:final value) when value.items.isEmpty => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: const [
                    MitraEmptyStateCard(
                      icon: Icons.assignment_outlined,
                      title: 'Belum Ada Pekerjaan',
                      message:
                          'Pekerjaan yang Anda terima dari tab Penawaran akan muncul di sini.',
                    ),
                  ],
                ),
              AsyncData(:final value) => Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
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
                              milliseconds: (index.clamp(0, 6)) * 35,
                            ),
                            child: _BookingListCard(
                              booking: booking,
                              onTap: () => context.push(
                                '/bookings/${booking.publicId}',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (value.lastPage > 1)
                      SafeArea(
                        top: false,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white.withValues(alpha: 0.96),
                            border: const Border(
                              top: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Row(
                            children: [
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                onPressed: value.currentPage > 1
                                    ? () => setState(() => _page -= 1)
                                    : null,
                                child: const Text('Sebelumnya'),
                              ),
                              Expanded(
                                child: Text(
                                  'Hal ${value.currentPage}/${value.lastPage} (${value.total})',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: AppColors.inkMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                onPressed: value.currentPage < value.lastPage
                                    ? () => setState(() => _page += 1)
                                    : null,
                                child: const Text('Selanjutnya'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            },
          ),
        ),
      ],
    );
  }
}

class _BookingsTopBar extends StatelessWidget {
  const _BookingsTopBar({required this.onRefresh});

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
                'Daftar Pekerjaan',
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Pantau progres tugas yang sudah diterima.',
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

String _bookingServiceMonogram(String? name, {bool isEmergency = false}) {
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

class _BookingListCard extends StatelessWidget {
  const _BookingListCard({
    required this.booking,
    required this.onTap,
  });

  final MitraBookingModel booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final addressParts = [
      if (booking.address?.district?.isNotEmpty == true)
        booking.address!.district!,
      if (booking.address?.city?.isNotEmpty == true) booking.address!.city!,
    ];
    final displayFee = booking.finalFee ??
        booking.totalEstimatedFee ??
        (booking.baseServiceFee + booking.visitFee);
    final feeLabel = booking.finalFee != null ? 'Biaya akhir' : 'Estimasi';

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
                code: _bookingServiceMonogram(
                  booking.service?.name,
                  isEmergency: booking.isEmergency,
                ),
                size: 42,
                backgroundColor: booking.isEmergency
                    ? AppColors.dangerSoft
                    : AppColors.sageSoft,
                foregroundColor:
                    booking.isEmergency ? AppColors.dangerDark : AppColors.sage,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.service?.name ?? 'Layanan Rumah',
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
              buildMitraBookingStatusBadge(booking.status),
            ],
          ),
          if (booking.isEmergency) ...[
            const SizedBox(height: 10),
            const EmergencyBadge(),
          ],
          if (booking.customer?.name != null || addressParts.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (booking.customer?.name != null)
              Row(
                children: [
                  const Icon(
                    Icons.person_outline_rounded,
                    size: 15,
                    color: AppColors.softSage,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      booking.customer!.name!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            if (addressParts.isNotEmpty) ...[
              const SizedBox(height: 4),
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
                      addressParts.join(', '),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$feeLabel: ${formatRupiah(displayFee)}',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.sageDark,
                      ),
                    ),
                    if (booking.scheduledAt != null ||
                        booking.acceptedAt != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        booking.scheduledAt != null
                            ? 'Jadwal: ${formatWitaDateTime(booking.scheduledAt)}'
                            : 'Diterima: ${formatWitaDateTime(booking.acceptedAt)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (booking.distanceMeters != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.sageSoft.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    formatDistance(booking.distanceMeters),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.sageDark,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.inkMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
