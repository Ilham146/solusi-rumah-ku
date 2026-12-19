import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../models/media_models.dart';
import '../models/payment_review_models.dart';
import '../models/wallet_models.dart';

import '../models/mitra_models.dart';
import '../network/api_client.dart';

class MitraRepository {
  MitraRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<MitraProfileModel?> getProfile() async {
    try {
      final response = await _apiClient.dio.get('/mitra/profile');
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraProfileModel.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      throw ApiClient.mapDioError(e);
    }
  }

  Future<MitraProfileModel> createProfile({
    String? businessName,
    String? bio,
    int serviceRadiusM = 10000,
    bool acceptsSos = false,
    String regionCode = 'ID-SN-MKS',
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/mitra/profile',
        data: {
          if (businessName != null && businessName.trim().isNotEmpty)
            'business_name': businessName.trim(),
          if (bio != null && bio.trim().isNotEmpty) 'bio': bio.trim(),
          'service_radius_m': serviceRadiusM,
          'accepts_sos': acceptsSos,
          'region_code': regionCode,
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<MitraProfileModel> updateProfile({
    String? businessName,
    bool clearBusinessName = false,
    String? bio,
    bool clearBio = false,
    int? serviceRadiusM,
    bool? acceptsSos,
    bool? isOnline,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (clearBusinessName)
          'business_name': null
        else if (businessName != null)
          'business_name': businessName,
        if (clearBio) 'bio': null else if (bio != null) 'bio': bio,
        if (serviceRadiusM != null) 'service_radius_m': serviceRadiusM,
        if (acceptsSos != null) 'accepts_sos': acceptsSos,
        if (isOnline != null) 'is_online': isOnline,
      };
      final response = await _apiClient.dio.patch(
        '/mitra/profile',
        data: payload,
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<MitraSkillModel>> syncSkills(
    List<MitraSkillModel> skills,
  ) async {
    try {
      final response = await _apiClient.dio.put(
        '/mitra/skills',
        data: {
          'skills': [for (final s in skills) s.toSyncJson()],
        },
      );
      final rawData = (response.data as Map<String, dynamic>)['data'];
      final list = rawData is List ? rawData : const <dynamic>[];
      return [
        for (final item in list)
          if (item is Map<String, dynamic>) MitraSkillModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<MitraAvailabilitySlotModel>> syncAvailability(
    List<MitraAvailabilitySlotModel> slots,
  ) async {
    try {
      final response = await _apiClient.dio.put(
        '/mitra/availability',
        data: {
          'slots': [for (final s in slots) s.toSyncJson()],
        },
      );
      final rawData = (response.data as Map<String, dynamic>)['data'];
      final list = rawData is List ? rawData : const <dynamic>[];
      return [
        for (final item in list)
          if (item is Map<String, dynamic>)
            MitraAvailabilitySlotModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<MitraLocationModel> updateLocation({
    required double lat,
    required double lng,
    double? accuracyM,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/mitra/location',
        data: {
          'lat': lat,
          'lng': lng,
          if (accuracyM != null) 'accuracy_m': accuracyM,
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraLocationModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<MitraOfferModel>> listOffers({String status = 'sent'}) async {
    try {
      final response = await _apiClient.dio.get(
        '/mitra/offers',
        queryParameters: {'status': status},
      );
      final rawData = (response.data as Map<String, dynamic>)['data'];
      final list = rawData is List ? rawData : const <dynamic>[];
      return [
        for (final item in list)
          if (item is Map<String, dynamic>) MitraOfferModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<MitraBookingModel> acceptOffer(String offerPublicId) async {
    try {
      final response = await _apiClient.dio.post(
        '/mitra/offers/$offerPublicId/accept',
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraBookingModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<MitraOfferModel> rejectOffer(
    String offerPublicId, {
    String? reason,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/mitra/offers/$offerPublicId/reject',
        data: {
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraOfferModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<PaginatedMitraBookingsModel> listBookings({
    String? status,
    int page = 1,
    int perPage = 15,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        '/mitra/bookings',
        queryParameters: {
          'page': page,
          'per_page': perPage,
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      final body = response.data as Map<String, dynamic>;
      final rawData = body['data'];
      final list = rawData is List ? rawData : const <dynamic>[];
      final meta = body['meta'] is Map<String, dynamic>
          ? body['meta'] as Map<String, dynamic>
          : const <String, dynamic>{};

      return PaginatedMitraBookingsModel(
        items: [
          for (final item in list)
            if (item is Map<String, dynamic>) MitraBookingModel.fromJson(item),
        ],
        currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
        lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
        perPage: (meta['per_page'] as num?)?.toInt() ?? perPage,
        total: (meta['total'] as num?)?.toInt() ?? list.length,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<MitraBookingModel> getBooking(String bookingPublicId) async {
    try {
      final response = await _apiClient.dio.get(
        '/mitra/bookings/$bookingPublicId',
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraBookingModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<MitraBookingModel> updateBookingStatus(
    String bookingPublicId, {
    required String status,
    String? note,
    int? finalFee,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/mitra/bookings/$bookingPublicId/status',
        data: {
          'status': status,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          if (finalFee != null) 'final_fee': finalFee,
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return MitraBookingModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<TechnicianDocumentModel>> listDocuments() async {
    try {
      final response = await _apiClient.dio.get('/mitra/documents');
      final raw = (response.data as Map<String, dynamic>)['data'] as List<dynamic>? ?? const [];
      return [
        for (final item in raw)
          if (item is Map<String, dynamic>) TechnicianDocumentModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<TechnicianDocumentModel> uploadDocument({
    required String documentType,
    required Uint8List bytes,
    required String filename,
    DateTime? expiresAt,
  }) async {
    try {
      final safeFilename = _normalizeUploadFilename(bytes, filename, fallback: 'document.jpg');
      String? expiresDate;
      if (expiresAt != null) {
        final y = expiresAt.year.toString().padLeft(4, '0');
        final m = expiresAt.month.toString().padLeft(2, '0');
        final d = expiresAt.day.toString().padLeft(2, '0');
        expiresDate = '$y-$m-$d';
      }

      final formData = FormData.fromMap({
        'document_type': documentType,
        'file': MultipartFile.fromBytes(bytes, filename: safeFilename),
        if (expiresDate != null) 'expires_at': expiresDate,
      });
      final response = await _apiClient.dio.post(
        '/mitra/documents',
        data: formData,
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      final data = (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      return TechnicianDocumentModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> deleteDocument(String documentPublicId) async {
    try {
      await _apiClient.dio.delete('/mitra/documents/$documentPublicId');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<BookingPhotoModel>> listBookingPhotos(String bookingPublicId) async {
    try {
      final response = await _apiClient.dio.get('/mitra/bookings/$bookingPublicId/photos');
      final raw = (response.data as Map<String, dynamic>)['data'] as List<dynamic>? ?? const [];
      return [
        for (final item in raw)
          if (item is Map<String, dynamic>) BookingPhotoModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingPhotoModel> uploadBookingPhoto(
    String bookingPublicId, {
    required Uint8List bytes,
    required String filename,
    required String photoType,
    String? caption,
    bool aiTrainingConsent = false,
  }) async {
    try {
      final safeFilename = _normalizeUploadFilename(bytes, filename, fallback: 'photo.jpg');
      final formData = FormData.fromMap({
        'photo': MultipartFile.fromBytes(bytes, filename: safeFilename),
        'photo_type': photoType,
        if (caption != null && caption.trim().isNotEmpty) 'caption': caption.trim(),
        'ai_training_consent': aiTrainingConsent ? '1' : '0',
      });
      final response = await _apiClient.dio.post(
        '/mitra/bookings/$bookingPublicId/photos',
        data: formData,
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      final data = (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      return BookingPhotoModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingPhotoModel> updateBookingPhotoAiConsent(
    String bookingPublicId,
    String photoPublicId, {
    required bool isGranted,
  }) async {
    try {
      final response = await _apiClient.dio.put(
        '/mitra/bookings/$bookingPublicId/photos/$photoPublicId/ai-consent',
        data: {'is_granted': isGranted},
      );
      final data =
          (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      return BookingPhotoModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> deleteBookingPhoto(String bookingPublicId, String photoPublicId) async {
    try {
      await _apiClient.dio.delete('/mitra/bookings/$bookingPublicId/photos/$photoPublicId');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<Uint8List> fetchMediaBytes(String contentPath) async {
    if (!contentPath.startsWith('/') || contentPath.startsWith('//')) {
      throw ApiException('Path media tidak valid.');
    }
    try {
      final response = await _apiClient.dio.get<List<int>>(
        contentPath,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {'Accept': '*/*'},
        ),
      );
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw ApiException('Konten media kosong.');
      }
      return data is Uint8List ? data : Uint8List.fromList(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingInvoiceModel> getBookingInvoice(String bookingPublicId) async {
    try {
      final response =
          await _apiClient.dio.get('/mitra/bookings/$bookingPublicId/invoice');
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingInvoiceModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingPaymentModel> confirmCashPayment(
    String bookingPublicId,
    String paymentPublicId,
  ) async {
    try {
      final response = await _apiClient.dio.post(
        '/mitra/bookings/$bookingPublicId/payments/$paymentPublicId/confirm-cash',
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingPaymentModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<PaginatedMitraReviewsModel> listReviews({int page = 1}) async {
    try {
      final response = await _apiClient.dio.get(
        '/mitra/reviews',
        queryParameters: {'page': page},
      );
      return PaginatedMitraReviewsModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<PaginatedWalletModel> getWallet({
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        '/mitra/wallet',
        queryParameters: {'page': page, 'per_page': perPage},
      );
      return PaginatedWalletModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<PaginatedPayoutsModel> listPayouts({
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        '/mitra/payouts',
        queryParameters: {'page': page, 'per_page': perPage},
      );
      return PaginatedPayoutsModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<PayoutActionResult> createPayout({
    required int amount,
    required String bankName,
    required String accountNumber,
    required String accountHolderName,
    String? notes,
  }) async {
    try {
      final trimmedNotes = notes?.trim();
      final response = await _apiClient.dio.post(
        '/mitra/payouts',
        data: {
          'amount': amount,
          'bank_name': bankName.trim(),
          'account_number': accountNumber.trim(),
          'account_holder_name': accountHolderName.trim(),
          if (trimmedNotes != null && trimmedNotes.isNotEmpty)
            'notes': trimmedNotes,
        },
      );
      return PayoutActionResult.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<PayoutActionResult> cancelPayout({
    required String publicId,
    String? reason,
  }) async {
    try {
      final trimmedReason = reason?.trim();
      final response = await _apiClient.dio.post(
        '/mitra/payouts/$publicId/cancel',
        data: {
          if (trimmedReason != null && trimmedReason.isNotEmpty)
            'reason': trimmedReason,
        },
      );
      return PayoutActionResult.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  String _normalizeUploadFilename(
    Uint8List bytes,
    String rawName, {
    required String fallback,
  }) {
    final trimmed = rawName.trim();
    final base = trimmed.isEmpty ? fallback : trimmed;
    final dot = base.lastIndexOf('.');
    final stem = dot > 0 ? base.substring(0, dot) : base;
    final ext = _sniffExtension(bytes);
    if (ext != null) return '$stem.$ext';
    return dot > 0 ? base : fallback;
  }

  String? _sniffExtension(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'jpg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    if (bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D) {
      return 'pdf';
    }
    return null;
  }
}