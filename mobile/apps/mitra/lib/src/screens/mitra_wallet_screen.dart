import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkAmbientBackdrop, SrkFadeSlideIn, SrkHairlineCard;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

const _bankQuickOptions = [
  'BCA',
  'BRI',
  'BNI',
  'Mandiri',
  'BSI',
  'GoPay',
  'OVO',
  'DANA',
];

class MitraWalletScreen extends ConsumerStatefulWidget {
  const MitraWalletScreen({super.key});

  @override
  ConsumerState<MitraWalletScreen> createState() => _MitraWalletScreenState();
}

class _MitraWalletScreenState extends ConsumerState<MitraWalletScreen> {
  int _selectedTab = 0;

  final List<TechnicianLedgerEntryModel> _extraEntries = [];
  int _entriesLastLoadedPage = 1;
  bool _loadingMoreEntries = false;

  final List<TechnicianPayoutRequestModel> _extraPayouts = [];
  int _payoutsLastLoadedPage = 1;
  bool _loadingMorePayouts = false;

  Future<void> _refresh() async {
    setState(() {
      _extraEntries.clear();
      _entriesLastLoadedPage = 1;
      _extraPayouts.clear();
      _payoutsLastLoadedPage = 1;
    });
    ref.invalidate(mitraWalletProvider);
    ref.invalidate(mitraPayoutsProvider);
    try {
      await Future.wait([
        ref.read(mitraWalletProvider.future),
        ref.read(mitraPayoutsProvider.future),
      ]);
    } catch (_) {}
  }

  Future<void> _loadMoreEntries(PaginatedWalletModel firstPage) async {
    final nextPage = _entriesLastLoadedPage + 1;
    if (_loadingMoreEntries || nextPage > firstPage.lastPage) return;

    setState(() => _loadingMoreEntries = true);
    try {
      final res =
          await ref.read(mitraRepositoryProvider).getWallet(page: nextPage);
      if (!mounted) return;
      setState(() {
        _extraEntries.addAll(res.entries);
        _entriesLastLoadedPage = res.currentPage;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _loadingMoreEntries = false);
    }
  }

  Future<void> _loadMorePayouts(PaginatedPayoutsModel firstPage) async {
    final nextPage = _payoutsLastLoadedPage + 1;
    if (_loadingMorePayouts || nextPage > firstPage.lastPage) return;

    setState(() => _loadingMorePayouts = true);
    try {
      final res =
          await ref.read(mitraRepositoryProvider).listPayouts(page: nextPage);
      if (!mounted) return;
      setState(() {
        _extraPayouts.addAll(res.items);
        _payoutsLastLoadedPage = res.currentPage;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _loadingMorePayouts = false);
    }
  }

  Future<void> _openPayoutSheet(WalletSummaryModel summary) async {
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.canvas,
      builder: (_) => _PayoutRequestSheet(summary: summary),
    );
    if (!mounted || submitted != true) return;

    setState(() => _selectedTab = 1);
    showMitraSnackBar(context, 'Pengajuan penarikan berhasil dibuat.');
    await _refresh();
  }

  Future<void> _confirmCancelPayout(TechnicianPayoutRequestModel payout) async {
    final result = await showDialog<_CancelDialogResult>(
      context: context,
      builder: (_) => _CancelPayoutDialog(payout: payout),
    );
    if (!mounted || result == null) return;

    try {
      await ref.read(mitraRepositoryProvider).cancelPayout(
            publicId: payout.publicId,
            reason: result.reason,
          );
      if (!mounted) return;
      showMitraSnackBar(
        context,
        'Pengajuan ${payout.payoutNumber} dibatalkan dan saldo dikembalikan.',
      );
      await _refresh();
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletAsync = ref.watch(mitraWalletProvider);
    final payoutsAsync = ref.watch(mitraPayoutsProvider);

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
            'Dompet & Payout',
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
          child: switch (walletAsync) {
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
                        : error.toString(),
                    onRetry: _refresh,
                  ),
                ],
              ),
            AsyncData(:final value) => _buildContent(
                context,
                wallet: value,
                payoutsAsync: payoutsAsync,
              ),
          },
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required PaginatedWalletModel wallet,
    required AsyncValue<PaginatedPayoutsModel> payoutsAsync,
  }) {
    final summary = wallet.summary;
    final allEntries = [...wallet.entries, ..._extraEntries];
    final hasMoreEntries = _entriesLastLoadedPage < wallet.lastPage;
    final payoutsTotal = switch (payoutsAsync) {
      AsyncData(:final value) => value.total,
      _ => null,
    };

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
          child: _BalanceHeroCard(
            summary: summary,
            onRequestPayout: () => _openPayoutSheet(summary),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 60),
          child: _SummaryGrid(summary: summary),
        ),
        if (summary.availableBalance < 0) ...[
          const SizedBox(height: AppSpacing.sm),
          SrkFadeSlideIn(
            delay: const Duration(milliseconds: 90),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.orangeSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.warmOrange.withValues(alpha: 0.45),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppColors.orangeDark,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Saldo negatif berasal dari potongan komisi pesanan tunai dan akan otomatis tertutup oleh pendapatan pesanan online berikutnya.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.orangeDark,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SrkFadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: _WalletTabBar(
            selectedIndex: _selectedTab,
            entriesCount: wallet.total,
            payoutsCount: payoutsTotal,
            onSelect: (idx) => setState(() => _selectedTab = idx),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_selectedTab == 0)
          ..._buildLedgerList(
            entries: allEntries,
            hasMore: hasMoreEntries,
            onLoadMore: () => _loadMoreEntries(wallet),
          )
        else
          ..._buildPayoutsList(payoutsAsync),
      ],
    );
  }

  List<Widget> _buildLedgerList({
    required List<TechnicianLedgerEntryModel> entries,
    required bool hasMore,
    required VoidCallback onLoadMore,
  }) {
    if (entries.isEmpty) {
      return const [
        MitraEmptyStateCard(
          icon: Icons.receipt_long_outlined,
          title: 'Belum ada mutasi ledger',
          message:
              'Pendapatan online, potongan komisi tunai, dan cadangan payout akan tercatat di sini secara otomatis.',
        ),
      ];
    }

    return [
      for (final entry in entries) ...[
        _LedgerEntryCard(entry: entry),
        const SizedBox(height: AppSpacing.sm),
      ],
      if (hasMore)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: OutlinedButton(
            onPressed: _loadingMoreEntries ? null : onLoadMore,
            child: _loadingMoreEntries
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.sage,
                    ),
                  )
                : const Text('Muat Mutasi Berikutnya'),
          ),
        ),
    ];
  }

  List<Widget> _buildPayoutsList(
    AsyncValue<PaginatedPayoutsModel> payoutsAsync,
  ) {
    return switch (payoutsAsync) {
      AsyncLoading() => const [
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(
              child: CircularProgressIndicator(
                color: AppColors.sage,
                strokeWidth: 2.5,
              ),
            ),
          ),
        ],
      AsyncError(:final error) => [
          MitraErrorRetryCard(
            message: error is ApiException ? error.message : error.toString(),
            onRetry: _refresh,
          ),
        ],
      AsyncData(:final value) => () {
          final allPayouts = [...value.items, ..._extraPayouts];
          final hasMore = _payoutsLastLoadedPage < value.lastPage;
          if (allPayouts.isEmpty) {
            return const <Widget>[
              MitraEmptyStateCard(
                icon: Icons.account_balance_outlined,
                title: 'Belum ada pengajuan payout',
                message:
                    'Setelah saldo mencapai batas minimal penarikan, Anda bisa mengajukan transfer ke rekening bank atau e-wallet.',
              ),
            ];
          }
          return <Widget>[
            for (final payout in allPayouts) ...[
              _PayoutCard(
                payout: payout,
                onCancel: payout.canCancel
                    ? () => _confirmCancelPayout(payout)
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (hasMore)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: OutlinedButton(
                  onPressed: _loadingMorePayouts
                      ? null
                      : () => _loadMorePayouts(value),
                  child: _loadingMorePayouts
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.sage,
                          ),
                        )
                      : const Text('Muat Payout Berikutnya'),
                ),
              ),
          ];
        }(),
    };
  }
}

class _BalanceHeroCard extends StatelessWidget {
  const _BalanceHeroCard({
    required this.summary,
    required this.onRequestPayout,
  });

  final WalletSummaryModel summary;
  final VoidCallback onRequestPayout;

  @override
  Widget build(BuildContext context) {
    final disabledReason = summary.canRequestPayout
        ? null
        : (summary.availableBalance < summary.minPayoutAmount
            ? 'Minimal tarik ${formatRupiah(summary.minPayoutAmount)} untuk mengajukan penarikan.'
            : 'Akun mitra harus terverifikasi sebelum mengajukan penarikan.');

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.sage, AppColors.sageDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: AppColors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Saldo Tersedia',
                  style: TextStyle(
                    color: AppColors.sageSoft,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Komisi ${summary.commissionRatePercent}%',
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            formatRupiah(summary.availableBalance),
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Dasar komisi: ${commissionBaseLabel(summary.commissionBase)} • Min. tarik ${formatRupiah(summary.minPayoutAmount)}',
            style: TextStyle(
              color: AppColors.white.withValues(alpha: 0.8),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _HeroStatPill(
                  label: 'Diproses',
                  value: formatRupiah(summary.pendingPayoutAmount),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _HeroStatPill(
                  label: 'Total Dicairkan',
                  value: formatRupiah(summary.totalPaidOut),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: summary.canRequestPayout ? onRequestPayout : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.sageDark,
                disabledBackgroundColor:
                    AppColors.white.withValues(alpha: 0.22),
                disabledForegroundColor:
                    AppColors.white.withValues(alpha: 0.72),
              ),
              icon: const Icon(Icons.payments_outlined, size: 19),
              label: const Text(
                'Ajukan Penarikan',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (disabledReason != null) ...[
            const SizedBox(height: 8),
            Text(
              disabledReason,
              style: TextStyle(
                color: AppColors.white.withValues(alpha: 0.82),
                fontSize: 11.5,
                height: 1.3,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.white.withValues(alpha: 0.78),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});

  final WalletSummaryModel summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _SummaryMetricTile(
                label: 'Pendapatan Bersih',
                value: formatRupiah(summary.totalEarnedNet),
                icon: Icons.trending_up_rounded,
                iconBg: AppColors.sageSoft,
                iconColor: AppColors.sageDark,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _SummaryMetricTile(
                label: 'Total Komisi',
                value: formatRupiah(summary.totalCommissionCharged),
                icon: Icons.percent_rounded,
                iconBg: AppColors.orangeSoft,
                iconColor: AppColors.orangeDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _SummaryMetricTile(
                label: 'Komisi Tunai',
                value: formatRupiah(summary.totalCashCommissionDue),
                icon: Icons.money_rounded,
                iconBg: AppColors.orangeSoft,
                iconColor: AppColors.orangeDark,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _SummaryMetricTile(
                label: 'Reversal Refund',
                value: formatRupiah(summary.totalRefundReversals),
                icon: Icons.undo_rounded,
                iconBg: AppColors.dangerSoft,
                iconColor: AppColors.dangerDark,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return SrkHairlineCard(
      padding: const EdgeInsets.all(14),
      color: AppColors.white,
      borderColor: AppColors.border,
      radius: 18,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletTabBar extends StatelessWidget {
  const _WalletTabBar({
    required this.selectedIndex,
    required this.entriesCount,
    required this.payoutsCount,
    required this.onSelect,
  });

  final int selectedIndex;
  final int entriesCount;
  final int? payoutsCount;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabPill(
              label: 'Mutasi ($entriesCount)',
              selected: selectedIndex == 0,
              onTap: () => onSelect(0),
            ),
          ),
          Expanded(
            child: _TabPill(
              label: payoutsCount != null
                  ? 'Payout ($payoutsCount)'
                  : 'Payout',
              selected: selectedIndex == 1,
              onTap: () => onSelect(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.sage : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.white : AppColors.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _LedgerEntryCard extends StatelessWidget {
  const _LedgerEntryCard({required this.entry});

  final TechnicianLedgerEntryModel entry;

  @override
  Widget build(BuildContext context) {
    final isCredit = entry.isCredit;
    final badgeBg = isCredit ? AppColors.sageSoft : AppColors.dangerSoft;
    final badgeFg = isCredit ? AppColors.sageDark : AppColors.dangerDark;
    final deltaText = isCredit
        ? '+${formatRupiah(entry.deltaAmount)}'
        : formatRupiah(entry.deltaAmount);

    return SrkHairlineCard(
      padding: const EdgeInsets.all(14),
      color: AppColors.white,
      borderColor: AppColors.border,
      radius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isCredit
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              color: badgeFg,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        ledgerEntryTypeLabel(entry.entryType),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      deltaText,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: badgeFg,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  entry.description,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.inkMuted,
                    height: 1.3,
                  ),
                ),
                if (entry.grossAmount > 0 && entry.commissionAmount > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Bruto ${formatRupiah(entry.grossAmount)} • Komisi ${formatRupiah(entry.commissionAmount)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.inkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatWitaDateTime(entry.createdAt),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ),
                    Text(
                      'Saldo: ${formatRupiah(entry.balanceAfter)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PayoutCard extends StatelessWidget {
  const _PayoutCard({
    required this.payout,
    this.onCancel,
  });

  final TechnicianPayoutRequestModel payout;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final statusBadge = switch (payout.status) {
      'paid' => MitraStatusBadge(
          label: payoutStatusLabel(payout.status),
          backgroundColor: AppColors.sageSoft,
          foregroundColor: AppColors.sageDark,
          icon: Icons.check_circle_outline_rounded,
        ),
      'approved' => MitraStatusBadge(
          label: payoutStatusLabel(payout.status),
          backgroundColor: AppColors.sageSoft,
          foregroundColor: AppColors.sage,
          icon: Icons.verified_outlined,
        ),
      'rejected' || 'cancelled' => MitraStatusBadge(
          label: payoutStatusLabel(payout.status),
          backgroundColor: AppColors.dangerSoft,
          foregroundColor: AppColors.dangerDark,
          icon: Icons.cancel_outlined,
        ),
      _ => MitraStatusBadge(
          label: payoutStatusLabel(payout.status),
          backgroundColor: AppColors.orangeSoft,
          foregroundColor: AppColors.orangeDark,
          icon: Icons.schedule_outlined,
        ),
    };

    return SrkHairlineCard(
      padding: const EdgeInsets.all(14),
      color: AppColors.white,
      borderColor: AppColors.border,
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  payout.payoutNumber,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                    fontSize: 13.5,
                  ),
                ),
              ),
              statusBadge,
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatRupiah(payout.amount),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              fontSize: 19,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.account_balance_outlined,
                size: 15,
                color: AppColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${payout.bankName} • ${payout.accountNumber}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'a.n. ${payout.accountHolderName}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.inkMuted,
            ),
          ),
          if (payout.transferReference != null &&
              payout.transferReference!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.sageSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Ref. Transfer: ${payout.transferReference}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.sageDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (payout.notes != null && payout.notes!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Catatan: ${payout.notes}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.inkMuted,
              ),
            ),
          ],
          if (payout.adminNotes != null && payout.adminNotes!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Catatan Admin: ${payout.adminNotes}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.orangeDark,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatWitaDateTime(payout.createdAt),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkMuted,
                  ),
                ),
              ),
              if (onCancel != null)
                TextButton(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 34),
                  ),
                  child: const Text(
                    'Batalkan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PayoutRequestSheet extends ConsumerStatefulWidget {
  const _PayoutRequestSheet({required this.summary});

  final WalletSummaryModel summary;

  @override
  ConsumerState<_PayoutRequestSheet> createState() =>
      _PayoutRequestSheetState();
}

class _PayoutRequestSheetState extends ConsumerState<_PayoutRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _bankCtrl = TextEditingController();
  final _accountNumberCtrl = TextEditingController();
  final _accountHolderCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final min = widget.summary.minPayoutAmount;
    final available = widget.summary.availableBalance;
    if (available >= min) {
      _amountCtrl.text = available.toString();
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _bankCtrl.dispose();
    _accountNumberCtrl.dispose();
    _accountHolderCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = int.tryParse(_amountCtrl.text.trim()) ?? 0;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(mitraRepositoryProvider).createPayout(
            amount: amount,
            bankName: _bankCtrl.text,
            accountNumber: _accountNumberCtrl.text,
            accountHolderName: _accountHolderCtrl.text,
            notes: _notesCtrl.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final min = widget.summary.minPayoutAmount;
    final available = widget.summary.availableBalance;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ajukan Penarikan Dana',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Saldo tersedia: ${formatRupiah(available)} • Min. ${formatRupiah(min)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.inkMuted,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.dangerDark,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Nominal Penarikan (Rp)',
                  hintText: 'Contoh: 50000',
                ),
                validator: (value) {
                  final parsed = int.tryParse((value ?? '').trim());
                  if (parsed == null || parsed <= 0) {
                    return 'Masukkan nominal penarikan yang valid.';
                  }
                  if (parsed < min) {
                    return 'Minimal penarikan adalah ${formatRupiah(min)}.';
                  }
                  if (parsed > available) {
                    return 'Nominal melebihi saldo tersedia (${formatRupiah(available)}).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (available >= min)
                    ActionChip(
                      label: Text('Min ${formatRupiah(min)}'),
                      onPressed: () =>
                          setState(() => _amountCtrl.text = min.toString()),
                    ),
                  if (available >= min)
                    ActionChip(
                      label: Text('Semua (${formatRupiah(available)})'),
                      onPressed: () => setState(
                        () => _amountCtrl.text = available.toString(),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _bankCtrl,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Bank / E-Wallet',
                  hintText: 'Contoh: BCA, BRI, Mandiri, GoPay',
                  counterText: '',
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Nama bank atau e-wallet wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final option in _bankQuickOptions)
                    ChoiceChip(
                      label: Text(option),
                      selected: _bankCtrl.text.trim().toLowerCase() ==
                          option.toLowerCase(),
                      onSelected: (_) =>
                          setState(() => _bankCtrl.text = option),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _accountNumberCtrl,
                keyboardType: TextInputType.text,
                maxLength: 40,
                decoration: const InputDecoration(
                  labelText: 'Nomor Rekening / No. E-Wallet',
                  hintText: 'Contoh: 8800123456',
                  counterText: '',
                ),
                validator: (value) {
                  final trimmed = (value ?? '').trim();
                  if (trimmed.isEmpty) {
                    return 'Nomor rekening wajib diisi.';
                  }
                  if (!RegExp(r'^[0-9A-Za-z\- ]{5,40}$').hasMatch(trimmed)) {
                    return 'Gunakan 5–40 karakter huruf, angka, spasi, atau strip.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _accountHolderCtrl,
                textCapitalization: TextCapitalization.words,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Nama Pemilik Rekening',
                  hintText: 'Sesuai buku tabungan / e-wallet',
                  counterText: '',
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Nama pemilik rekening wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Tambahan info jika diperlukan',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.white,
                        ),
                      )
                    : const Text(
                        'Kirim Pengajuan Payout',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CancelDialogResult {
  const _CancelDialogResult({this.reason});

  final String? reason;
}

class _CancelPayoutDialog extends StatefulWidget {
  const _CancelPayoutDialog({required this.payout});

  final TechnicianPayoutRequestModel payout;

  @override
  State<_CancelPayoutDialog> createState() => _CancelPayoutDialogState();
}

class _CancelPayoutDialogState extends State<_CancelPayoutDialog> {
  final _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Batalkan Pengajuan?',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pengajuan ${widget.payout.payoutNumber} sebesar ${formatRupiah(widget.payout.amount)} akan dibatalkan dan saldo langsung dikembalikan ke dompet Anda.',
            style: const TextStyle(fontSize: 13.5, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reasonCtrl,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Alasan (opsional)',
              hintText: 'Contoh: Salah nomor rekening',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _CancelDialogResult(reason: _reasonCtrl.text.trim()),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            minimumSize: const Size(0, 42),
          ),
          child: const Text('Batalkan Payout'),
        ),
      ],
    );
  }
}