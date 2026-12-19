import 'package:dio/dio.dart';

import '../models/ai_models.dart';
import '../network/api_client.dart';

class AiRepository {
  AiRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<AiStatusModel> getStatus() async {
    try {
      final response = await _apiClient.dio.get('/ai/status');
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return AiStatusModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<AiTriageResultModel> triage({
    required String description,
    bool isEmergencyHint = false,
    bool hasPhotos = false,
    int photoCount = 0,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/ai/triage',
        data: {
          'description': description.trim(),
          'is_emergency_hint': isEmergencyHint,
          'has_photos': hasPhotos,
          'photo_count': photoCount.clamp(0, 10),
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return AiTriageResultModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}