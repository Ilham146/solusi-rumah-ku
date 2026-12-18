import 'package:dio/dio.dart';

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
}