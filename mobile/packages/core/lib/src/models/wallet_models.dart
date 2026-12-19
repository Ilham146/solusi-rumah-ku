int _wInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

bool _wBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final s = value?.toString().toLowerCase();
  return s == 'true' || s == '1';
}

DateTime? _wDateTime(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

Map<String, dynamic> _wMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

String ledgerEntryTypeLabel(String type) => switch (type) {
      'earning_credit' => 'Pendapatan Online',
      'commission_debit' => 'Komisi Tunai',
      'refund_reversal' => 'Pembalikan Refund',
      'payout_reserve' => 'Cadangan Payout',
      'payout_refund' => 'Pengembalian Payout',
      'manual_adjustment' => 'Penyesuaian Manual',
      _ => type,
    };

String payoutStatusLabel(String status) => switch (status) {
      'pending' => 'Menunggu',
      'approved' => 'Disetujui',
      'paid' => 'Dibayar',
      'rejected' => 'Ditolak',
      'cancelled' => 'Dibatalkan',
      _ => status,
    };

String commissionBaseLabel(String base) => switch (base) {
      'service_only' => 'Biaya layanan',
      'invoice_total' => 'Total invoice',
      _ => base,
    };

class WalletSummaryModel {
  const WalletSummaryModel({
    required this.currency,
    required this.availableBalance,
    required this.pendingPayoutAmount,
    required this.totalPaidOut,
    required this.totalEarnedNet,
    required this.totalCommissionCharged,
    required this.totalCashCommissionDue,
    required this.totalRefundReversals,
    required this.commissionRateBps,
    required this.commissionRatePercent,
    required this.commissionBase,
    required this.minPayoutAmount,
    required this.canRequestPayout,
  });

  final String currency;
  final int availableBalance;
  final int pendingPayoutAmount;
  final int totalPaidOut;
  final int totalEarnedNet;
  final int totalCommissionCharged;
  final int totalCashCommissionDue;
  final int totalRefundReversals;
  final int commissionRateBps;
  final String commissionRatePercent;
  final String commissionBase;
  final int minPayoutAmount;
  final bool canRequestPayout;

  factory WalletSummaryModel.fromJson(Map<String, dynamic> json) {
    return WalletSummaryModel(
      currency: json['currency']?.toString() ?? 'IDR',
      availableBalance: _wInt(json['available_balance']),
      pendingPayoutAmount: _wInt(json['pending_payout_amount']),
      totalPaidOut: _wInt(json['total_paid_out']),
      totalEarnedNet: _wInt(json['total_earned_net']),
      totalCommissionCharged: _wInt(json['total_commission_charged']),
      totalCashCommissionDue: _wInt(json['total_cash_commission_due']),
      totalRefundReversals: _wInt(json['total_refund_reversals']),
      commissionRateBps: _wInt(json['commission_rate_bps']),
      commissionRatePercent: json['commission_rate_percent']?.toString() ?? '0',
      commissionBase: json['commission_base']?.toString() ?? 'invoice_total',
      minPayoutAmount: _wInt(json['min_payout_amount']),
      canRequestPayout: _wBool(json['can_request_payout']),
    );
  }
}

class TechnicianLedgerEntryModel {
  const TechnicianLedgerEntryModel({
    required this.publicId,
    required this.entryType,
    required this.direction,
    required this.grossAmount,
    required this.commissionRateBps,
    required this.commissionAmount,
    required this.deltaAmount,
    required this.balanceAfter,
    required this.currency,
    required this.description,
    required this.metadata,
    this.createdAt,
  });

  final String publicId;
  final String entryType;
  final String direction;
  final int grossAmount;
  final int commissionRateBps;
  final int commissionAmount;
  final int deltaAmount;
  final int balanceAfter;
  final String currency;
  final String description;
  final Map<String, dynamic> metadata;
  final DateTime? createdAt;

  bool get isCredit => direction == 'credit' || deltaAmount > 0;

  factory TechnicianLedgerEntryModel.fromJson(Map<String, dynamic> json) {
    return TechnicianLedgerEntryModel(
      publicId: json['public_id']?.toString() ?? '',
      entryType: json['entry_type']?.toString() ?? '',
      direction: json['direction']?.toString() ?? '',
      grossAmount: _wInt(json['gross_amount']),
      commissionRateBps: _wInt(json['commission_rate_bps']),
      commissionAmount: _wInt(json['commission_amount']),
      deltaAmount: _wInt(json['delta_amount']),
      balanceAfter: _wInt(json['balance_after']),
      currency: json['currency']?.toString() ?? 'IDR',
      description: json['description']?.toString() ?? '',
      metadata: _wMap(json['metadata']),
      createdAt: _wDateTime(json['created_at']),
    );
  }
}

class TechnicianPayoutRequestModel {
  const TechnicianPayoutRequestModel({
    required this.publicId,
    required this.payoutNumber,
    required this.amount,
    required this.currency,
    required this.bankName,
    required this.accountNumber,
    required this.accountHolderName,
    required this.status,
    this.notes,
    this.adminNotes,
    this.transferReference,
    this.approvedAt,
    this.paidAt,
    this.rejectedAt,
    this.cancelledAt,
    this.createdAt,
  });

  final String publicId;
  final String payoutNumber;
  final int amount;
  final String currency;
  final String bankName;
  final String accountNumber;
  final String accountHolderName;
  final String status;
  final String? notes;
  final String? adminNotes;
  final String? transferReference;
  final DateTime? approvedAt;
  final DateTime? paidAt;
  final DateTime? rejectedAt;
  final DateTime? cancelledAt;
  final DateTime? createdAt;

  bool get canCancel => status == 'pending';

  factory TechnicianPayoutRequestModel.fromJson(Map<String, dynamic> json) {
    return TechnicianPayoutRequestModel(
      publicId: json['public_id']?.toString() ?? '',
      payoutNumber: json['payout_number']?.toString() ?? '',
      amount: _wInt(json['amount']),
      currency: json['currency']?.toString() ?? 'IDR',
      bankName: json['bank_name']?.toString() ?? '',
      accountNumber: json['account_number']?.toString() ?? '',
      accountHolderName: json['account_holder_name']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      notes: json['notes']?.toString(),
      adminNotes: json['admin_notes']?.toString(),
      transferReference: json['transfer_reference']?.toString(),
      approvedAt: _wDateTime(json['approved_at']),
      paidAt: _wDateTime(json['paid_at']),
      rejectedAt: _wDateTime(json['rejected_at']),
      cancelledAt: _wDateTime(json['cancelled_at']),
      createdAt: _wDateTime(json['created_at']),
    );
  }
}

class PaginatedWalletModel {
  const PaginatedWalletModel({
    required this.summary,
    required this.entries,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final WalletSummaryModel summary;
  final List<TechnicianLedgerEntryModel> entries;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory PaginatedWalletModel.fromJson(Map<String, dynamic> json) {
    final data = _wMap(json['data']);
    final meta = _wMap(json['meta']);
    final rawEntries = data['entries'];
    final entries = rawEntries is List
        ? rawEntries
            .whereType()
            .map((e) => TechnicianLedgerEntryModel.fromJson(
                Map<String, dynamic>.from(e)))
            .toList()
        : <TechnicianLedgerEntryModel>[];

    return PaginatedWalletModel(
      summary: WalletSummaryModel.fromJson(_wMap(data['summary'])),
      entries: entries,
      currentPage: _wInt(meta['current_page']) == 0 ? 1 : _wInt(meta['current_page']),
      lastPage: _wInt(meta['last_page']) == 0 ? 1 : _wInt(meta['last_page']),
      perPage: _wInt(meta['per_page']) == 0 ? 20 : _wInt(meta['per_page']),
      total: _wInt(meta['total']),
    );
  }
}

class PaginatedPayoutsModel {
  const PaginatedPayoutsModel({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final List<TechnicianPayoutRequestModel> items;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory PaginatedPayoutsModel.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    final meta = _wMap(json['meta']);
    final items = rawData is List
        ? rawData
            .whereType()
            .map((e) => TechnicianPayoutRequestModel.fromJson(
                Map<String, dynamic>.from(e)))
            .toList()
        : <TechnicianPayoutRequestModel>[];

    return PaginatedPayoutsModel(
      items: items,
      currentPage: _wInt(meta['current_page']) == 0 ? 1 : _wInt(meta['current_page']),
      lastPage: _wInt(meta['last_page']) == 0 ? 1 : _wInt(meta['last_page']),
      perPage: _wInt(meta['per_page']) == 0 ? 20 : _wInt(meta['per_page']),
      total: _wInt(meta['total']),
    );
  }
}

class PayoutActionResult {
  const PayoutActionResult({
    required this.payout,
    required this.wallet,
  });

  final TechnicianPayoutRequestModel payout;
  final WalletSummaryModel wallet;

  factory PayoutActionResult.fromJson(Map<String, dynamic> json) {
    return PayoutActionResult(
      payout: TechnicianPayoutRequestModel.fromJson(_wMap(json['data'])),
      wallet: WalletSummaryModel.fromJson(_wMap(json['wallet'])),
    );
  }
}