import 'media_models.dart';
import 'payment_review_models.dart';

int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString());
}

double? _asDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

DateTime? _asDateTime(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

class BookingEstimateModel {
  const BookingEstimateModel({
    required this.serviceSlug,
    required this.isEmergency,
    this.safetyDisclaimer,
    required this.baseServiceFee,
    required this.visitFee,
    this.distanceMeters,
    this.billableDistanceMeters,
    this.totalEstimatedFee,
    required this.withinServiceArea,
    required this.nearbyTechniciansCount,
    this.currency = 'IDR',
  });

  final String serviceSlug;
  final bool isEmergency;
  final String? safetyDisclaimer;
  final int baseServiceFee;
  final int visitFee;
  final int? distanceMeters;
  final int? billableDistanceMeters;
  final int? totalEstimatedFee;
  final bool withinServiceArea;
  final int nearbyTechniciansCount;
  final String currency;

  factory BookingEstimateModel.fromJson(Map<String, dynamic> json) {
    return BookingEstimateModel(
      serviceSlug: json['service_slug']?.toString() ?? '',
      isEmergency: json['is_emergency'] == true,
      safetyDisclaimer: json['safety_disclaimer']?.toString(),
      baseServiceFee: _asInt(json['base_service_fee']) ?? 0,
      visitFee: _asInt(json['visit_fee']) ?? 0,
      distanceMeters: _asInt(json['distance_meters']),
      billableDistanceMeters: _asInt(json['billable_distance_meters']),
      totalEstimatedFee: _asInt(json['total_estimated_fee']),
      withinServiceArea: json['within_service_area'] == true,
      nearbyTechniciansCount: _asInt(json['nearby_technicians_count']) ?? 0,
      currency: json['currency']?.toString() ?? 'IDR',
    );
  }
}

class BookingStatusHistoryModel {
  const BookingStatusHistoryModel({
    this.fromStatus,
    required this.toStatus,
    required this.actorType,
    this.note,
    this.createdAt,
  });

  final String? fromStatus;
  final String toStatus;
  final String actorType;
  final String? note;
  final DateTime? createdAt;

  factory BookingStatusHistoryModel.fromJson(Map<String, dynamic> json) {
    return BookingStatusHistoryModel(
      fromStatus: json['from_status']?.toString(),
      toStatus: json['to_status']?.toString() ?? '',
      actorType: json['actor_type']?.toString() ?? '',
      note: json['note']?.toString(),
      createdAt: _asDateTime(json['created_at']),
    );
  }
}

class BookingServiceRefModel {
  const BookingServiceRefModel({
    required this.publicId,
    required this.slug,
    required this.name,
    this.categoryName,
  });

  final String publicId;
  final String slug;
  final String name;
  final String? categoryName;

  factory BookingServiceRefModel.fromJson(Map<String, dynamic> json) {
    return BookingServiceRefModel(
      publicId: json['public_id']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      categoryName: json['category_name']?.toString(),
    );
  }
}

class BookingHomeRefModel {
  const BookingHomeRefModel({
    required this.publicId,
    required this.name,
  });

  final String publicId;
  final String name;

  factory BookingHomeRefModel.fromJson(Map<String, dynamic> json) {
    return BookingHomeRefModel(
      publicId: json['public_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
    );
  }
}

class BookingAddressRefModel {
  const BookingAddressRefModel({
    required this.publicId,
    required this.label,
    required this.streetAddress,
  });

  final String publicId;
  final String label;
  final String streetAddress;

  factory BookingAddressRefModel.fromJson(Map<String, dynamic> json) {
    return BookingAddressRefModel(
      publicId: json['public_id']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      streetAddress: json['street_address']?.toString() ?? '',
    );
  }
}

class BookingTechnicianModel {
  const BookingTechnicianModel({
    required this.publicId,
    this.name,
    this.businessName,
    this.ratingAvg,
  });

  final String publicId;
  final String? name;
  final String? businessName;
  final double? ratingAvg;

  factory BookingTechnicianModel.fromJson(Map<String, dynamic> json) {
    return BookingTechnicianModel(
      publicId: json['public_id']?.toString() ?? '',
      name: json['name']?.toString(),
      businessName: json['business_name']?.toString(),
      ratingAvg: _asDouble(json['rating_avg']),
    );
  }
}

class BookingModel {
  const BookingModel({
    required this.publicId,
    required this.bookingCode,
    required this.status,
    required this.isEmergency,
    required this.problemDescription,
    this.safetyDisclaimerAcceptedAt,
    this.scheduledAt,
    this.timezone = 'Asia/Makassar',
    required this.baseServiceFee,
    required this.visitFee,
    this.distanceMeters,
    this.totalEstimatedFee,
    this.finalFee,
    this.currency = 'IDR',
    this.cancellationReason,
    this.acceptedAt,
    this.startedAt,
    this.completedAt,
    this.cancelledAt,
    this.createdAt,
    this.service,
    this.home,
    this.address,
    this.technician,
    this.photos = const [],
    this.invoice,
    this.review,
    this.statusHistories = const [],
  });

  final String publicId;
  final String bookingCode;
  final String status;
  final bool isEmergency;
  final String problemDescription;
  final DateTime? safetyDisclaimerAcceptedAt;
  final DateTime? scheduledAt;
  final String timezone;
  final int baseServiceFee;
  final int visitFee;
  final int? distanceMeters;
  final int? totalEstimatedFee;
  final int? finalFee;
  final String currency;
  final String? cancellationReason;
  final DateTime? acceptedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final DateTime? createdAt;
  final BookingServiceRefModel? service;
  final BookingHomeRefModel? home;
  final BookingAddressRefModel? address;
  final BookingTechnicianModel? technician;
  final List<BookingPhotoModel> photos;
  final BookingInvoiceModel? invoice;
  final BookingReviewModel? review;

  bool get canReview =>
      status == 'completed' && review == null && technician != null;
  final List<BookingStatusHistoryModel> statusHistories;

  bool get isTerminal =>
      status == 'completed' || status == 'cancelled' || status == 'expired';

  bool get canUploadProblemPhoto => !isTerminal;

  bool get canCancel =>
      status == 'pending' || status == 'offering' || status == 'accepted';

  String get statusLabel => bookingStatusLabel(status);

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'] as List<dynamic>? ?? const [];
    final rawHistories = json['status_histories'] as List<dynamic>? ?? const [];

    return BookingModel(
      publicId: json['public_id']?.toString() ?? '',
      bookingCode: json['booking_code']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      isEmergency: json['is_emergency'] == true,
      problemDescription: json['problem_description']?.toString() ?? '',
      safetyDisclaimerAcceptedAt:
          _asDateTime(json['safety_disclaimer_accepted_at']),
      scheduledAt: _asDateTime(json['scheduled_at']),
      timezone: json['timezone']?.toString() ?? 'Asia/Makassar',
      baseServiceFee: _asInt(json['base_service_fee']) ?? 0,
      visitFee: _asInt(json['visit_fee']) ?? 0,
      distanceMeters: _asInt(json['distance_meters']),
      totalEstimatedFee: _asInt(json['total_estimated_fee']),
      finalFee: _asInt(json['final_fee']),
      currency: json['currency']?.toString() ?? 'IDR',
      cancellationReason: json['cancellation_reason']?.toString(),
      acceptedAt: _asDateTime(json['accepted_at']),
      startedAt: _asDateTime(json['started_at']),
      completedAt: _asDateTime(json['completed_at']),
      cancelledAt: _asDateTime(json['cancelled_at']),
      createdAt: _asDateTime(json['created_at']),
      service: json['service'] is Map<String, dynamic>
          ? BookingServiceRefModel.fromJson(
              json['service'] as Map<String, dynamic>,
            )
          : null,
      home: json['home'] is Map<String, dynamic>
          ? BookingHomeRefModel.fromJson(json['home'] as Map<String, dynamic>)
          : null,
      address: json['address'] is Map<String, dynamic>
          ? BookingAddressRefModel.fromJson(
              json['address'] as Map<String, dynamic>,
            )
          : null,
      technician: json['technician'] is Map<String, dynamic>
          ? BookingTechnicianModel.fromJson(
              json['technician'] as Map<String, dynamic>,
            )
          : null,
      photos: [
        for (final item in rawPhotos)
          if (item is Map<String, dynamic>)
            BookingPhotoModel.fromJson(item),
      ],
      invoice: json['invoice'] is Map<String, dynamic>
          ? BookingInvoiceModel.fromJson(
              json['invoice'] as Map<String, dynamic>,
            )
          : null,
      review: json['review'] is Map<String, dynamic>
          ? BookingReviewModel.fromJson(
              json['review'] as Map<String, dynamic>,
            )
          : null,
      statusHistories: [
        for (final item in rawHistories)
          if (item is Map<String, dynamic>)
            BookingStatusHistoryModel.fromJson(item),
      ],
    );
  }
}

class PaginatedBookingsModel {
  const PaginatedBookingsModel({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final List<BookingModel> items;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;
}

String bookingStatusLabel(String status) {
  return switch (status) {
    'pending' => 'Menunggu Teknisi',
    'offering' => 'Mencari Teknisi',
    'accepted' => 'Teknisi Diterima',
    'en_route' => 'Menuju Lokasi',
    'arrived' => 'Teknisi Tiba',
    'in_progress' => 'Sedang Dikerjakan',
    'completed' => 'Selesai',
    'cancelled' => 'Dibatalkan',
    _ => status,
  };
}