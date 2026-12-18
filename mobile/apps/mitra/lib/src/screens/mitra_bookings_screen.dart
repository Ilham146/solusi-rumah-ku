import 'package:core/core.dart';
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
      appBar: AppBar(
        title: const Text('Daftar Pekerjaan'),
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
                    'Daftarkan profil mitra di Beranda untuk mengelola pekerjaan Anda.',
                actionLabel: 'Ke Beranda',
                onAction: () => context.go('/home'),
              ),
            ],
          ),
        AsyncData() => _buildBookingsBody(context),
      },
    );
  }

  Widget _buildBookingsBody(BuildContext context) {
    final filter = _currentFilter;
    final bookingsAsync = ref.watch(mitraBookingsProvider(filter));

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
                      setState(() {
                        _selectedStatus = _filters[i].$1;
                        _page = 1;
                      });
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
            child: switch (bookingsAsync) {
              AsyncLoading() =>
                const Center(child: CircularProgressIndicator()),
              AsyncError(:final error) => ListView(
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
                        padding: const EdgeInsets.all(AppSpacing.md),
                        itemCount: value.items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) => _BookingListCard(
                          booking: value.items[index],
                          onTap: () => context.push(
                            '/bookings/${value.items[index].publicId}',
                          ),
                        ),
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
                          decoration: const BoxDecoration(
                            color: AppColors.white,
                            border: Border(
                              top: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Row(
                            children: [
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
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
                                      ?.copyWith(color: AppColors.inkMuted),
                                ),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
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

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                const SizedBox(height: AppSpacing.sm),
                const EmergencyBadge(),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (booking.customer?.name != null)
                Text(
                  'Pelanggan: ${booking.customer!.name!}',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                ),
              if (addressParts.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  addressParts.join(', '),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$feeLabel: ${formatRupiah(displayFee)}',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.sageDark,
                      ),
                    ),
                  ),
                  if (booking.distanceMeters != null)
                    Text(
                      formatDistance(booking.distanceMeters),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.inkMuted,
                  ),
                ],
              ),
              if (booking.scheduledAt != null || booking.acceptedAt != null) ...[
                const SizedBox(height: 4),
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
      ),
    );
  }
}