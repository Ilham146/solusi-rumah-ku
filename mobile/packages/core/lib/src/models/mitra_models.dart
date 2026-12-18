import 'booking_models.dart';
import 'media_models.dart';
import 'payment_review_models.dart';

int? _mInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString());
}

double? _mDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

DateTime? _mDateTime(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

class MitraLocationModel {
  const MitraLocationModel({
    required this.latitude,
    required this.longitude,
    this.accuracyM,
    this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final double? accuracyM;
  final DateTime? recordedAt;

  factory MitraLocationModel.fromJson(Map<String, dynamic> json) {
    return MitraLocationModel(
      latitude: _mDouble(json['latitude']) ?? 0,
      longitude: _mDouble(json['longitude']) ?? 0,
      accuracyM: _mDouble(json['accuracy_m']),
      recordedAt: _mDateTime(json['recorded_at']),
    );
  }
}

class MitraSkillModel {
  const MitraSkillModel({
    required this.serviceSlug,
    this.serviceName,
    this.isEmergency = false,
    this.experienceYears = 0,
    this.isActive = true,
  });

  final String serviceSlug;
  final String? serviceName;
  final bool isEmergency;
  final int experienceYears;
  final bool isActive;

  factory MitraSkillModel.fromJson(Map<String, dynamic> json) {
    return MitraSkillModel(
      serviceSlug: json['service_slug']?.toString() ?? '',
      serviceName: json['service_name']?.toString(),
      isEmergency: json['is_emergency'] == true,
      experienceYears: _mInt(json['experience_years']) ?? 0,
      isActive: json['is_active'] == null ? true : json['is_active'] == true,
    );
  }

  Map<String, dynamic> toSyncJson() => {
        'service_slug': serviceSlug,
        'experience_years': experienceYears,
        'is_active': isActive,
      };
}

class MitraAvailabilitySlotModel {
  const MitraAvailabilitySlotModel({
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.isActive = true,
  });

  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final bool isActive;

  factory MitraAvailabilitySlotModel.fromJson(Map<String, dynamic> json) {
    return MitraAvailabilitySlotModel(
      dayOfWeek: _mInt(json['day_of_week']) ?? 1,
      startTime: json['start_time']?.toString() ?? '08:00',
      endTime: json['end_time']?.toString() ?? '17:00',
      isActive: json['is_active'] == null ? true : json['is_active'] == true,
    );
  }

  Map<String, dynamic> toSyncJson() => {
        'day_of_week': dayOfWeek,
        'start_time': startTime,
        'end_time': endTime,
        'is_active': isActive,
      };
}

class MitraProfileModel {
  const MitraProfileModel({
    required this.publicId,
    this.businessName,
    this.bio,
    required this.verificationStatus,
    this.verificationNotes,
    this.verifiedAt,
    required this.isOnline,
    required this.acceptsSos,
    required this.serviceRadiusM,
    required this.regionCode,
    this.ratingAvg,
    this.completedJobsCount = 0,
    this.location,
    this.skills = const [],
    this.availabilities = const [],
  });

  final String publicId;
  final String? businessName;
  final String? bio;
  final String verificationStatus;
  final String? verificationNotes;
  final DateTime? verifiedAt;
  final bool isOnline;
  final bool acceptsSos;
  final int serviceRadiusM;
  final String regionCode;
  final double? ratingAvg;
  final int completedJobsCount;
  final MitraLocationModel? location;
  final List<MitraSkillModel> skills;
  final List<MitraAvailabilitySlotModel> availabilities;

  bool get isVerified => verificationStatus == 'verified';

  String get verificationLabel => mitraVerificationLabel(verificationStatus);

  factory MitraProfileModel.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'] as List<dynamic>? ?? const [];
    final rawSlots = json['availabilities'] as List<dynamic>? ?? const [];

    return MitraProfileModel(
      publicId: json['public_id']?.toString() ?? '',
      businessName: json['business_name']?.toString(),
      bio: json['bio']?.toString(),
      verificationStatus: json['verification_status']?.toString() ?? 'pending',
      verificationNotes: json['verification_notes']?.toString(),
      verifiedAt: _mDateTime(json['verified_at']),
      isOnline: json['is_online'] == true,
      acceptsSos: json['accepts_sos'] == true,
      serviceRadiusM: _mInt(json['service_radius_m']) ?? 10000,
      regionCode: json['region_code']?.toString() ?? 'ID-SN-MKS',
      ratingAvg: _mDouble(json['rating_avg']),
      completedJobsCount: _mInt(json['completed_jobs_count']) ?? 0,
      location: json['location'] is Map<String, dynamic>
          ? MitraLocationModel.fromJson(
              json['location'] as Map<String, dynamic>,
            )
          : null,
      skills: [
        for (final item in rawSkills)
          if (item is Map<String, dynamic>) MitraSkillModel.fromJson(item),
      ],
      availabilities: [
        for (final item in rawSlots)
          if (item is Map<String, dynamic>)
            MitraAvailabilitySlotModel.fromJson(item),
      ],
    );
  }
}

class MitraOfferAreaModel {
  const MitraOfferAreaModel({
    this.district,
    this.city,
    this.province,
  });

  final String? district;
  final String? city;
  final String? province;

  String get summary => [
        if (district != null && district!.isNotEmpty) district!,
        if (city != null && city!.isNotEmpty) city!,
      ].join(', ');

  factory MitraOfferAreaModel.fromJson(Map<String, dynamic> json) {
    return MitraOfferAreaModel(
      district: json['district']?.toString(),
      city: json['city']?.toString(),
      province: json['province']?.toString(),
    );
  }
}

class MitraOfferServiceModel {
  const MitraOfferServiceModel({
    required this.slug,
    required this.name,
    this.categoryName,
  });

  final String slug;
  final String name;
  final String? categoryName;

  factory MitraOfferServiceModel.fromJson(Map<String, dynamic> json) {
    return MitraOfferServiceModel(
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      categoryName: json['category_name']?.toString(),
    );
  }
}

class MitraOfferBookingPreviewModel {
  const MitraOfferBookingPreviewModel({
    required this.publicId,
    required this.bookingCode,
    required this.isEmergency,
    required this.problemDescription,
    this.scheduledAt,
    required this.baseServiceFee,
    this.currency = 'IDR',
    this.service,
    this.area,
  });

  final String publicId;
  final String bookingCode;
  final bool isEmergency;
  final String problemDescription;
  final DateTime? scheduledAt;
  final int baseServiceFee;
  final String currency;
  final MitraOfferServiceModel? service;
  final MitraOfferAreaModel? area;

  factory MitraOfferBookingPreviewModel.fromJson(Map<String, dynamic> json) {
    return MitraOfferBookingPreviewModel(
      publicId: json['public_id']?.toString() ?? '',
      bookingCode: json['booking_code']?.toString() ?? '',
      isEmergency: json['is_emergency'] == true,
      problemDescription: json['problem_description']?.toString() ?? '',
      scheduledAt: _mDateTime(json['scheduled_at']),
      baseServiceFee: _mInt(json['base_service_fee']) ?? 0,
      currency: json['currency']?.toString() ?? 'IDR',
      service: json['service'] is Map<String, dynamic>
          ? MitraOfferServiceModel.fromJson(
              json['service'] as Map<String, dynamic>,
            )
          : null,
      area: json['area'] is Map<String, dynamic>
          ? MitraOfferAreaModel.fromJson(json['area'] as Map<String, dynamic>)
          : null,
    );
  }
}

class MitraOfferModel {
  const MitraOfferModel({
    required this.publicId,
    required this.status,
    this.distanceMeters,
    this.offeredVisitFee,
    this.expiresAt,
    this.respondedAt,
    this.rejectionReason,
    this.booking,
  });

  final String publicId;
  final String status;
  final int? distanceMeters;
  final int? offeredVisitFee;
  final DateTime? expiresAt;
  final DateTime? respondedAt;
  final String? rejectionReason;
  final MitraOfferBookingPreviewModel? booking;

  bool get canRespond => status == 'sent';

  String get statusLabel => switch (status) {
        'sent' => 'Menunggu Respons',
        'accepted' => 'Diterima',
        'rejected' => 'Ditolak',
        'expired' => 'Kedaluwarsa',
        'cancelled' => 'Dibatalkan',
        _ => status,
      };

  factory MitraOfferModel.fromJson(Map<String, dynamic> json) {
    return MitraOfferModel(
      publicId: json['public_id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'sent',
      distanceMeters: _mInt(json['distance_meters']),
      offeredVisitFee: _mInt(json['offered_visit_fee']),
      expiresAt: _mDateTime(json['expires_at']),
      respondedAt: _mDateTime(json['responded_at']),
      rejectionReason: json['rejection_reason']?.toString(),
      booking: json['booking'] is Map<String, dynamic>
          ? MitraOfferBookingPreviewModel.fromJson(
              json['booking'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

class MitraCustomerInfoModel {
  const MitraCustomerInfoModel({
    this.name,
    this.phone,
  });

  final String? name;
  final String? phone;

  factory MitraCustomerInfoModel.fromJson(Map<String, dynamic> json) {
    return MitraCustomerInfoModel(
      name: json['name']?.toString(),
      phone: json['phone']?.toString(),
    );
  }
}

class MitraAddressInfoModel {
  const MitraAddressInfoModel({
    this.label,
    required this.streetAddress,
    this.district,
    this.city,
    this.province,
  });

  final String? label;
  final String streetAddress;
  final String? district;
  final String? city;
  final String? province;

  factory MitraAddressInfoModel.fromJson(Map<String, dynamic> json) {
    return MitraAddressInfoModel(
      label: json['label']?.toString(),
      streetAddress: json['street_address']?.toString() ?? '',
      district: json['district']?.toString(),
      city: json['city']?.toString(),
      province: json['province']?.toString(),
    );
  }
}

class MitraServiceRefModel {
  const MitraServiceRefModel({
    this.publicId,
    required this.slug,
    required this.name,
    this.categoryName,
  });

  final String? publicId;
  final String slug;
  final String name;
  final String? categoryName;

  factory MitraServiceRefModel.fromJson(Map<String, dynamic> json) {
    return MitraServiceRefModel(
      publicId: json['public_id']?.toString(),
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      categoryName: json['category_name']?.toString(),
    );
  }
}

class MitraCoordinatesModel {
  const MitraCoordinatesModel({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  factory MitraCoordinatesModel.fromJson(Map<String, dynamic> json) {
    return MitraCoordinatesModel(
      latitude: _mDouble(json['latitude']) ?? 0,
      longitude: _mDouble(json['longitude']) ?? 0,
    );
  }
}

class MitraBookingModel {
  const MitraBookingModel({
    required this.publicId,
    required this.bookingCode,
    required this.status,
    required this.isEmergency,
    required this.problemDescription,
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
    this.service,
    this.customer,
    this.address,
    this.serviceLocation,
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
  final MitraServiceRefModel? service;
  final MitraCustomerInfoModel? customer;
  final MitraAddressInfoModel? address;
  final MitraCoordinatesModel? serviceLocation;
  final List<BookingPhotoModel> photos;
  final BookingInvoiceModel? invoice;
  final BookingReviewModel? review;
  final List<BookingStatusHistoryModel> statusHistories;

  bool get isTerminal =>
      status == 'completed' || status == 'cancelled' || status == 'expired';

  bool get canUploadPhotos =>
      status == 'accepted' ||
      status == 'en_route' ||
      status == 'arrived' ||
      status == 'in_progress' ||
      status == 'completed';

  String get statusLabel => bookingStatusLabel(status);

  List<String> get nextAllowedStatuses => switch (status) {
        'accepted' => const ['en_route', 'cancelled'],
        'en_route' => const ['arrived', 'cancelled'],
        'arrived' => const ['in_progress', 'cancelled'],
        'in_progress' => const ['completed', 'cancelled'],
        _ => const [],
      };

  factory MitraBookingModel.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'] as List<dynamic>? ?? const [];
    final rawHistories = json['status_histories'] as List<dynamic>? ?? const [];

    return MitraBookingModel(
      publicId: json['public_id']?.toString() ?? '',
      bookingCode: json['booking_code']?.toString() ?? '',
      status: json['status']?.toString() ?? 'accepted',
      isEmergency: json['is_emergency'] == true,
      problemDescription: json['problem_description']?.toString() ?? '',
      scheduledAt: _mDateTime(json['scheduled_at']),
      timezone: json['timezone']?.toString() ?? 'Asia/Makassar',
      baseServiceFee: _mInt(json['base_service_fee']) ?? 0,
      visitFee: _mInt(json['visit_fee']) ?? 0,
      distanceMeters: _mInt(json['distance_meters']),
      totalEstimatedFee: _mInt(json['total_estimated_fee']),
      finalFee: _mInt(json['final_fee']),
      currency: json['currency']?.toString() ?? 'IDR',
      cancellationReason: json['cancellation_reason']?.toString(),
      acceptedAt: _mDateTime(json['accepted_at']),
      startedAt: _mDateTime(json['started_at']),
      completedAt: _mDateTime(json['completed_at']),
      cancelledAt: _mDateTime(json['cancelled_at']),
      service: json['service'] is Map<String, dynamic>
          ? MitraServiceRefModel.fromJson(
              json['service'] as Map<String, dynamic>,
            )
          : null,
      customer: json['customer'] is Map<String, dynamic>
          ? MitraCustomerInfoModel.fromJson(
              json['customer'] as Map<String, dynamic>,
            )
          : null,
      address: json['address'] is Map<String, dynamic>
          ? MitraAddressInfoModel.fromJson(
              json['address'] as Map<String, dynamic>,
            )
          : null,
      serviceLocation: json['service_location'] is Map<String, dynamic>
          ? MitraCoordinatesModel.fromJson(
              json['service_location'] as Map<String, dynamic>,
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

class PaginatedMitraBookingsModel {
  const PaginatedMitraBookingsModel({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
  });

  final List<MitraBookingModel> items;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;
}

String mitraVerificationLabel(String status) {
  return switch (status) {
    'verified' => 'Terverifikasi',
    'pending' => 'Menunggu Verifikasi',
    'rejected' => 'Ditolak',
    'suspended' => 'Ditangguhkan',
    _ => status,
  };
}

String indonesianDayLabel(int dayOfWeek) {
  return switch (dayOfWeek) {
    1 => 'Senin',
    2 => 'Selasa',
    3 => 'Rabu',
    4 => 'Kamis',
    5 => 'Jumat',
    6 => 'Sabtu',
    7 => 'Minggu',
    _ => 'Hari $dayOfWeek',
  };
}