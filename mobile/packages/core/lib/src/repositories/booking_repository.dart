import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../models/media_models.dart';
import '../models/payment_review_models.dart';

import '../models/booking_models.dart';
import '../network/api_client.dart';

class BookingRepository {
  BookingRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<PaginatedBookingsModel> listBookings({
    String? status,
    bool? emergency,
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final query = <String, dynamic>{
        'page': page,
        'per_page': perPage,
        if (status != null && status.isNotEmpty) 'status': status,
        if (emergency != null) 'emergency': emergency ? 1 : 0,
      };
      final response = await _apiClient.dio.get(
        '/bookings',
        queryParameters: query,
      );
      final body = response.data as Map<String, dynamic>;
      final rawData = body['data'];
      final list = rawData is List ? rawData : const <dynamic>[];
      final meta = body['meta'] is Map<String, dynamic>
          ? body['meta'] as Map<String, dynamic>
          : const <String, dynamic>{};

      return PaginatedBookingsModel(
        items: [
          for (final item in list)
            if (item is Map<String, dynamic>) BookingModel.fromJson(item),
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

  Future<BookingEstimateModel> estimateBooking({
    required String homePublicId,
    String? homeAddressPublicId,
    required String serviceSlug,
  }) async {
    try {
      final payload = <String, dynamic>{
        'home_public_id': homePublicId,
        if (homeAddressPublicId != null && homeAddressPublicId.isNotEmpty)
          'home_address_public_id': homeAddressPublicId,
        'service_slug': serviceSlug,
      };
      final response = await _apiClient.dio.post(
        '/bookings/estimate',
        data: payload,
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingEstimateModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingModel> createBooking({
    required String homePublicId,
    String? homeAddressPublicId,
    required String serviceSlug,
    required String problemDescription,
    DateTime? scheduledAt,
    bool safetyDisclaimerAccepted = false,
  }) async {
    try {
      final payload = <String, dynamic>{
        'home_public_id': homePublicId,
        if (homeAddressPublicId != null && homeAddressPublicId.isNotEmpty)
          'home_address_public_id': homeAddressPublicId,
        'service_slug': serviceSlug,
        'problem_description': problemDescription,
        if (scheduledAt != null)
          'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'safety_disclaimer_accepted': safetyDisclaimerAccepted,
      };
      final response = await _apiClient.dio.post('/bookings', data: payload);
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingModel> getBooking(String publicId) async {
    try {
      final response = await _apiClient.dio.get('/bookings/$publicId');
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingModel> cancelBooking(
    String publicId, {
    String? reason,
  }) async {
    try {
      final payload = <String, dynamic>{
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      };
      final response = await _apiClient.dio.post(
        '/bookings/$publicId/cancel',
        data: payload,
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<BookingPhotoModel>> listPhotos(String bookingPublicId) async {
    try {
      final response = await _apiClient.dio.get('/bookings/$bookingPublicId/photos');
      final raw = (response.data as Map<String, dynamic>)['data'] as List<dynamic>? ?? const [];
      return [
        for (final item in raw)
          if (item is Map<String, dynamic>) BookingPhotoModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingPhotoModel> uploadPhoto(
    String bookingPublicId, {
    required Uint8List bytes,
    required String filename,
    String photoType = 'problem',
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
        '/bookings/$bookingPublicId/photos',
        data: formData,
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      final data = (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      return BookingPhotoModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingPhotoModel> updatePhotoAiConsent(
    String bookingPublicId,
    String photoPublicId, {
    required bool isGranted,
  }) async {
    try {
      final response = await _apiClient.dio.put(
        '/bookings/$bookingPublicId/photos/$photoPublicId/ai-consent',
        data: {'is_granted': isGranted},
      );
      final data =
          (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      return BookingPhotoModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> deletePhoto(String bookingPublicId, String photoPublicId) async {
    try {
      await _apiClient.dio.delete('/bookings/$bookingPublicId/photos/$photoPublicId');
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

  Future<BookingInvoiceModel> getInvoice(String bookingPublicId) async {
    try {
      final response =
          await _apiClient.dio.get('/bookings/$bookingPublicId/invoice');
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingInvoiceModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingPaymentModel> initiatePayment(
    String bookingPublicId, {
    required String method,
    String? paymentChannel,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/bookings/$bookingPublicId/payments',
        data: {
          'method': method,
          if (paymentChannel != null && paymentChannel.trim().isNotEmpty)
            'payment_channel': paymentChannel.trim(),
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingPaymentModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingReviewModel?> getReview(String bookingPublicId) async {
    try {
      final response =
          await _apiClient.dio.get('/bookings/$bookingPublicId/review');
      final raw = (response.data as Map<String, dynamic>)['data'];
      if (raw is Map<String, dynamic>) {
        return BookingReviewModel.fromJson(raw);
      }
      return null;
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<BookingReviewModel> submitReview(
    String bookingPublicId, {
    required int rating,
    String? comment,
    List<String> tags = const [],
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/bookings/$bookingPublicId/review',
        data: {
          'rating': rating,
          if (comment != null && comment.trim().isNotEmpty)
            'comment': comment.trim(),
          if (tags.isNotEmpty) 'tags': tags,
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return BookingReviewModel.fromJson(data);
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
    return null;
  }
}