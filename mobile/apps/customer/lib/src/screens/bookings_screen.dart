import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/service_ui_helpers.dart';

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pesanan Saya'),
        actions: [
          IconButton(
            tooltip: 'Pesan layanan baru',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push('/services'),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
              itemBuilder: (context, index) {
                final (status, label) = _filters[index];
                return FilterChip(
                  label: Text(label),
                  selected: _selectedStatus == status,
                  onSelected: (_) => setState(() => _selectedStatus = status),
                );
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(bookingsProvider(filter));
              },
              child: switch (bookingsAsync) {
                AsyncLoading() =>
                  const Center(child: CircularProgressIndicator()),
                AsyncError(:final error) => ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Gagal memuat daftar pesanan',
                                style: textTheme.titleSmall?.copyWith(
                                  color: AppColors.danger,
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
                      ),
                    ],
                  ),
                AsyncData(:final value) when value.items.isEmpty => ListView(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    children: [
                      Column(
                        children: [
                          const Icon(
                            Icons.receipt_long_outlined,
                            size: 48,
                            color: AppColors.inkMuted,
                          ),
                          const SizedBox(height: AppSpacing.sm),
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
                          FilledButton(
                            onPressed: () => context.push('/services'),
                            child: const Text('Jelajahi Layanan'),
                          ),
                        ],
                      ),
                    ],
                  ),
                AsyncData(:final value) => ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: value.items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final booking = value.items[index];
                      final statusColor =
                          bookingStatusForeground(booking.status);
                      final statusBg = bookingStatusBackground(booking.status);

                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () =>
                              context.push('/bookings/${booking.publicId}'),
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
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusBg,
                                        borderRadius: BorderRadius.circular(8),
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
                                const SizedBox(height: AppSpacing.xs),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        booking.service?.name ?? 'Layanan',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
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
                                          color: const Color(0xFFFDF2F1),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: AppColors.danger,
                                          ),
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
                                if (booking.address != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    '${booking.home?.name ?? ''} - '
                                    '${booking.address!.streetAddress}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                                        formatWitaDateTime(booking.createdAt),
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatRupiah(
                                        booking.finalFee ??
                                            booking.totalEstimatedFee,
                                      ),
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.sageDark,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              },
            ),
          ),
        ],
      ),
    );
  }
}