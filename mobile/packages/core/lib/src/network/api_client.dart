import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.errors});

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? errors;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    String? baseUrl,
    String? hostHeader,
    void Function()? onUnauthorized,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? ApiConfig.baseUrl,
            connectTimeout: ApiConfig.connectTimeout,
            receiveTimeout: ApiConfig.receiveTimeout,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              if ((hostHeader ?? ApiConfig.hostHeader).isNotEmpty)
                'Host': hostHeader ?? ApiConfig.hostHeader,
            },
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await tokenStorage.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401 && onUnauthorized != null) {
            await tokenStorage.clearToken();
            onUnauthorized();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;

  static ApiException mapDioError(DioException e) {
    final statusCode = e.response?.statusCode;
    final data = e.response?.data;

    if (data is Map<String, dynamic>) {
      final errors = data['errors'] is Map<String, dynamic>
          ? data['errors'] as Map<String, dynamic>
          : null;
      final firstValidationMessage = errors?.values
          .whereType<List>()
          .expand((list) => list)
          .map((item) => item.toString())
          .firstOrNull;

      return ApiException(
        firstValidationMessage ??
            data['message']?.toString() ??
            'Terjadi kesalahan pada server.',
        statusCode: statusCode,
        errors: errors,
      );
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi jaringan Anda.',
        statusCode: statusCode,
      );
    }

    return ApiException(
      'Permintaan gagal diproses.',
      statusCode: statusCode,
    );
  }
}