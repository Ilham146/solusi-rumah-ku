int? _prInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '');
}

double? _prDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

DateTime? _prDateTime(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

String invoiceStatusLabel(String status) => switch (status) {
      'issued' => 'Belum Dibayar',
      'paid' => 'Lunas',
      'void' => 'Dibatalkan',
      _ => status,
    };

String paymentStatusLabel(String status) => switch (status) {
      'pending' => 'Menunggu',
      'paid' => 'Lunas',
      'failed' => 'Gagal',
      'expired' => 'Kedaluwarsa',
      'cancelled' => 'Dibatalkan',
      'refunded' => 'Dikembalikan',
      _ => status,
    };

String paymentMethodLabel(String method) => switch (method) {
      'cash' => 'Tunai',
      'gateway' => 'Online',
      _ => method,
    };

String paymentChannelLabel(String? channel) => switch (channel) {
      'cash' => 'Tunai',
      'qris' => 'QRIS',
      'gopay' => 'GoPay',
      'shopeepay' => 'ShopeePay',
      'bca_va' => 'BCA Virtual Account',
      'bni_va' => 'BNI Virtual Account',
      'bri_va' => 'BRI Virtual Account',
      'mandiri_va' => 'Mandiri Virtual Account',
      'permata_va' => 'Permata Virtual Account',
      null || '' => '-',
      _ => channel.toUpperCase(),
    };

const List<String> gatewayPaymentChannels = [
  'qris',
  'gopay',
  'shopeepay',
  'bca_va',
  'bni_va',
  'bri_va',
  'mandiri_va',
  'permata_va',
];

const List<String> reviewTagOptions = [
  'ramah',
  'tepat_waktu',
  'rapi',
  'komunikatif',
  'hasil_bagus',
  'harga_sesuai',
];

String reviewTagLabel(String tag) => switch (tag) {
      'ramah' => 'Ramah',
      'tepat_waktu' => 'Tepat Waktu',
      'rapi' => 'Rapi & Bersih',
      'komunikatif' => 'Komunikatif',
      'hasil_bagus' => 'Hasil Bagus',
      'harga_sesuai' => 'Harga Sesuai',
      _ => tag,
    };

String confirmedByLabel(String? actorType) => switch (actorType) {
      'technician' => 'Teknisi',
      'admin' => 'Admin',
      'webhook' => 'Gateway Pembayaran',
      null || '' => '-',
      _ => actorType,
    };

class BookingPaymentModel {
  const BookingPaymentModel({
    required this.publicId,
    required this.method,
    required this.provider,
    required this.externalOrderId,
    this.paymentChannel,
    required this.amount,
    this.currency = 'IDR',
    required this.status,
    this.snapToken,
    this.paymentUrl,
    this.expiresAt,
    this.paidAt,
    this.confirmedByType,
    this.createdAt,
  });

  final String publicId;
  final String method;
  final String provider;
  final String externalOrderId;
  final String? paymentChannel;
  final int amount;
  final String currency;
  final String status;
  final String? snapToken;
  final String? paymentUrl;
  final DateTime? expiresAt;
  final DateTime? paidAt;
  final String? confirmedByType;
  final DateTime? createdAt;

  bool get isCash => method == 'cash';
  bool get isGateway => method == 'gateway';
  bool get isPending => status == 'pending';
  bool get isPaid => status == 'paid';
  bool get isMockProvider => provider == 'mock';

  String get methodLabel => paymentMethodLabel(method);
  String get statusLabel => paymentStatusLabel(status);
  String get channelLabel => paymentChannelLabel(paymentChannel);
  String get confirmedByText => confirmedByLabel(confirmedByType);

  factory BookingPaymentModel.fromJson(Map<String, dynamic> json) {
    return BookingPaymentModel(
      publicId: json['public_id']?.toString() ?? '',
      method: json['method']?.toString() ?? 'cash',
      provider: json['provider']?.toString() ?? 'cash',
      externalOrderId: json['external_order_id']?.toString() ?? '',
      paymentChannel: json['payment_channel']?.toString(),
      amount: _prInt(json['amount']) ?? 0,
      currency: json['currency']?.toString() ?? 'IDR',
      status: json['status']?.toString() ?? 'pending',
      snapToken: json['snap_token']?.toString(),
      paymentUrl: json['payment_url']?.toString(),
      expiresAt: _prDateTime(json['expires_at']),
      paidAt: _prDateTime(json['paid_at']),
      confirmedByType: json['confirmed_by_type']?.toString(),
      createdAt: _prDateTime(json['created_at']),
    );
  }
}

class BookingInvoiceModel {
  const BookingInvoiceModel({
    required this.publicId,
    required this.invoiceNumber,
    required this.baseServiceFee,
    required this.visitFee,
    this.adjustmentFee = 0,
    required this.totalAmount,
    this.currency = 'IDR',
    required this.status,
    this.issuedAt,
    this.paidAt,
    this.voidedAt,
    this.notes,
    this.payments = const [],
  });

  final String publicId;
  final String invoiceNumber;
  final int baseServiceFee;
  final int visitFee;
  final int adjustmentFee;
  final int totalAmount;
  final String currency;
  final String status;
  final DateTime? issuedAt;
  final DateTime? paidAt;
  final DateTime? voidedAt;
  final String? notes;
  final List<BookingPaymentModel> payments;

  bool get isPaid => status == 'paid';
  bool get isVoid => status == 'void';
  bool get canPay => status == 'issued' && totalAmount > 0;
  String get statusLabel => invoiceStatusLabel(status);

  BookingPaymentModel? get latestPendingPayment {
    for (final p in payments) {
      if (p.isPending) return p;
    }
    return null;
  }

  BookingPaymentModel? get latestPaidPayment {
    for (final p in payments) {
      if (p.isPaid) return p;
    }
    return null;
  }

  factory BookingInvoiceModel.fromJson(Map<String, dynamic> json) {
    final rawPayments = json['payments'] as List<dynamic>? ?? const [];

    return BookingInvoiceModel(
      publicId: json['public_id']?.toString() ?? '',
      invoiceNumber: json['invoice_number']?.toString() ?? '',
      baseServiceFee: _prInt(json['base_service_fee']) ?? 0,
      visitFee: _prInt(json['visit_fee']) ?? 0,
      adjustmentFee: _prInt(json['adjustment_fee']) ?? 0,
      totalAmount: _prInt(json['total_amount']) ?? 0,
      currency: json['currency']?.toString() ?? 'IDR',
      status: json['status']?.toString() ?? 'issued',
      issuedAt: _prDateTime(json['issued_at']),
      paidAt: _prDateTime(json['paid_at']),
      voidedAt: _prDateTime(json['voided_at']),
      notes: json['notes']?.toString(),
      payments: [
        for (final item in rawPayments)
          if (item is Map<String, dynamic>) BookingPaymentModel.fromJson(item),
      ],
    );
  }
}

class BookingReviewModel {
  const BookingReviewModel({
    required this.publicId,
    required this.rating,
    this.comment,
    this.tags = const [],
    this.isVisible = true,
    this.customerName,
    this.bookingCode,
    this.serviceName,
    this.createdAt,
  });

  final String publicId;
  final int rating;
  final String? comment;
  final List<String> tags;
  final bool isVisible;
  final String? customerName;
  final String? bookingCode;
  final String? serviceName;
  final DateTime? createdAt;

  factory BookingReviewModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'] as List<dynamic>? ?? const [];

    return BookingReviewModel(
      publicId: json['public_id']?.toString() ?? '',
      rating: _prInt(json['rating']) ?? 5,
      comment: json['comment']?.toString(),
      tags: [
        for (final tag in rawTags)
          if (tag != null && tag.toString().isNotEmpty) tag.toString(),
      ],
      isVisible: json['is_visible'] != false,
      customerName: json['customer_name']?.toString(),
      bookingCode: json['booking_code']?.toString(),
      serviceName: json['service_name']?.toString(),
      createdAt: _prDateTime(json['created_at']),
    );
  }
}

class MitraReviewsSummaryModel {
  const MitraReviewsSummaryModel({
    this.ratingAvg = 0,
    this.reviewsCount = 0,
  });

  final double ratingAvg;
  final int reviewsCount;

  factory MitraReviewsSummaryModel.fromJson(Map<String, dynamic> json) {
    return MitraReviewsSummaryModel(
      ratingAvg: _prDouble(json['rating_avg']) ?? 0,
      reviewsCount: _prInt(json['reviews_count']) ?? 0,
    );
  }
}

class PaginatedMitraReviewsModel {
  const PaginatedMitraReviewsModel({
    required this.items,
    required this.summary,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final List<BookingReviewModel> items;
  final MitraReviewsSummaryModel summary;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory PaginatedMitraReviewsModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['data'] as List<dynamic>? ?? const [];
    final summaryMap = json['summary'] is Map<String, dynamic>
        ? json['summary'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final meta = json['meta'] is Map<String, dynamic>
        ? json['meta'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return PaginatedMitraReviewsModel(
      items: [
        for (final item in rawItems)
          if (item is Map<String, dynamic>) BookingReviewModel.fromJson(item),
      ],
      summary: MitraReviewsSummaryModel.fromJson(summaryMap),
      currentPage: _prInt(meta['current_page']) ?? 1,
      lastPage: _prInt(meta['last_page']) ?? 1,
      perPage: _prInt(meta['per_page']) ?? 20,
      total: _prInt(meta['total']) ?? rawItems.length,
    );
  }
}