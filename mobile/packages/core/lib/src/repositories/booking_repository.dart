import 'package:dio/dio.dart';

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
}