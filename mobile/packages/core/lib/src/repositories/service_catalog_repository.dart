import 'package:dio/dio.dart';

import '../models/service_models.dart';
import '../network/api_client.dart';

class ServiceCatalogRepository {
  ServiceCatalogRepository({required ApiClient apiClient})
      : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<List<ServiceCategoryModel>> listCategories() async {
    try {
      final response = await _apiClient.dio.get('/service-categories');
      final rawData = (response.data as Map<String, dynamic>)['data'];
      final list = rawData is List ? rawData : const <dynamic>[];
      return [
        for (final item in list)
          if (item is Map<String, dynamic>)
            ServiceCategoryModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<List<ServiceModel>> listServices({
    String? categorySlug,
    bool? emergency,
  }) async {
    try {
      final query = <String, dynamic>{
        if (categorySlug != null && categorySlug.isNotEmpty)
          'category': categorySlug,
        if (emergency != null) 'emergency': emergency ? 1 : 0,
      };
      final response = await _apiClient.dio.get(
        '/services',
        queryParameters: query.isEmpty ? null : query,
      );
      final rawData = (response.data as Map<String, dynamic>)['data'];
      final list = rawData is List ? rawData : const <dynamic>[];
      return [
        for (final item in list)
          if (item is Map<String, dynamic>) ServiceModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<ServiceModel> getService(String slug) async {
    try {
      final response = await _apiClient.dio.get('/services/$slug');
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return ServiceModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}