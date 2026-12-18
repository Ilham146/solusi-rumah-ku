import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkAmbientBackdrop, SrkFadeSlideIn, SrkHairlineCard;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

const _revStarColor = Color(0xFFE09F3E);

class MitraReviewsScreen extends ConsumerStatefulWidget {
  const MitraReviewsScreen({super.key});

  @override
  ConsumerState<MitraReviewsScreen> createState() => _MitraReviewsScreenState();
}

class _MitraReviewsScreenState extends ConsumerState<MitraReviewsScreen> {
  final List<BookingReviewModel> _extraItems = [];
  int _extraLastLoadedPage = 1;
  bool _loadingMore = false;

  Future<void> _refresh() async {
    setState(() {
      _extraItems.clear();
      _extraLastLoadedPage = 1;
    });
    ref.invalidate(mitraReviewsProvider);
    ref.invalidate(mitraProfileProvider);
    try {
      await ref.read(mitraReviewsProvider.future);
    } catch (_) {}
  }

  Future<void> _loadMore(PaginatedMitraReviewsModel firstPage) async {
    final nextPage = _extraLastLoadedPage + 1;
    if (_loadingMore || nextPage > firstPage.lastPage) return;

    setState(() => _loadingMore = true);
    try {
      final res =
          await ref.read(mitraRepositoryProvider).listReviews(page: nextPage);
      if (!mounted) return;
      setState(() {
        _extraItems.addAll(res.items);
        _extraLastLoadedPage = res.currentPage;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$d/$m/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final reviewsAsync = ref.watch(mitraReviewsProvider);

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
            'Ulasan & Rating',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              onPressed: _refresh,
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: _refresh,
          child: switch (reviewsAsync) {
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
                    color: AppColors.white,
                    borderColor: AppColors.border,
                    radius: 18,
                    child: Column(
                      children: [
                        Text(error.toString()),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton(
                          onPressed: _refresh,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            AsyncData(value: final firstPage) => () {
                final items = [...firstPage.items, ..._extraItems];
                final hasMore = _extraLastLoadedPage < firstPage.lastPage;

                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  children: [
                    SrkFadeSlideIn(
                      child: SrkHairlineCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        color: AppColors.white.withValues(alpha: 0.96),
                        borderColor: AppColors.border,
                        radius: 20,
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: AppColors.sageSoft,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                firstPage.summary.reviewsCount > 0
                                    ? firstPage.summary.ratingAvg
                                        .toStringAsFixed(1)
                                    : '-',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.sage,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      for (var i = 1; i <= 5; i++)
                                        Icon(
                                          i <=
                                                  firstPage.summary.ratingAvg
                                                      .round()
                                              ? Icons.star_rounded
                                              : Icons.star_outline_rounded,
                                          color: _revStarColor,
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${firstPage.summary.reviewsCount} ulasan tampil',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.ink
                                              .withValues(alpha: 0.72),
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
                    if (items.isEmpty)
                      SrkHairlineCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        color: AppColors.white.withValues(alpha: 0.94),
                        borderColor: AppColors.border,
                        radius: 18,
                        child: Column(
                          children: [
                            Icon(
                              Icons.rate_review_outlined,
                              size: 40,
                              color: AppColors.sage.withValues(alpha: 0.7),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            const Text(
                              'Belum ada ulasan dari pelanggan.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      for (final review in items) ...[
                        SrkHairlineCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          color: AppColors.white.withValues(alpha: 0.96),
                          borderColor: AppColors.border,
                          radius: 18,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      review.customerName ?? 'Pelanggan',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ),
                                  for (var i = 1; i <= 5; i++)
                                    Icon(
                                      i <= review.rating
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      color: _revStarColor,
                                      size: 16,
                                    ),
                                ],
                              ),
                              if (review.serviceName != null ||
                                  review.bookingCode != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (review.serviceName != null)
                                      review.serviceName!,
                                    if (review.bookingCode != null)
                                      review.bookingCode!,
                                    if (review.createdAt != null)
                                      _formatDate(review.createdAt!),
                                  ].join(' • '),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color:
                                        AppColors.ink.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                              if (review.tags.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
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
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  review.comment!,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (hasMore)
                        Center(
                          child: OutlinedButton(
                            onPressed: _loadingMore
                                ? null
                                : () => _loadMore(firstPage),
                            child: Text(
                              _loadingMore ? 'Memuat...' : 'Muat Lebih Banyak',
                            ),
                          ),
                        ),
                    ],
                  ],
                );
              }(),
          },
        ),
      ),
    );
  }
}