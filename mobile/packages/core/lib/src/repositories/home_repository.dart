import 'package:dio/dio.dart';

import '../models/home_models.dart';
import '../network/api_client.dart';

class HomeRepository {
  HomeRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

    Future<List<HomeModel>> listHomes() async {
    try {
      final response = await _apiClient.dio.get('/homes');
      final rawData = (response.data as Map<String, dynamic>)['data'];
      final data = rawData is List ? rawData : const <dynamic>[];
      return [
        for (final item in data)
          if (item is Map<String, dynamic>) HomeModel.fromJson(item),
      ];
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }



  Future<HomeModel> createHome({
    required String name,
    required HomeAddressModel address,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/homes',
        data: {
          'name': name,
          'address': address.toCreateJson(),
        },
      );
      final data = (response.data as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      return HomeModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> deleteHome(String publicId) async {
    try {
      await _apiClient.dio.delete('/homes/$publicId');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}