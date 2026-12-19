import 'package:dio/dio.dart';

import '../models/auth_models.dart';
import '../network/api_client.dart';
import '../storage/token_storage.dart';

class AuthRepository {
  AuthRepository({
    required ApiClient apiClient,
    required TokenStorage tokenStorage,
  })  : _apiClient = apiClient,
        _tokenStorage = tokenStorage;

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<OtpDispatchResult> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/auth/register',
        data: {
          'name': name,
          'email': email,
          'phone': phone,
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );
      return OtpDispatchResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<OtpDispatchResult> requestOtp({
    required String phone,
    String purpose = 'login',
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/auth/otp/request',
        data: {
          'phone': phone,
          'purpose': purpose,
        },
      );
      return OtpDispatchResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<AuthSession> verifyOtp({
    required String phone,
    required String purpose,
    required String code,
    String appTarget = 'customer',
    String platform = 'android',
    String? deviceLabel,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/auth/otp/verify',
        data: {
          'phone': phone,
          'purpose': purpose,
          // Selalu kirim sebagai String agar nol di depan tidak hilang.
          'code': code.trim(),
          'app_target': appTarget,
          'platform': platform,
          if (deviceLabel != null) 'device_label': deviceLabel,
        },
      );
      final session = AuthSession.fromJson(
        response.data as Map<String, dynamic>,
      );
      await _tokenStorage.saveToken(session.token);
      return session;
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<AuthUser> me() async {
    try {
      final response = await _apiClient.dio.get('/auth/me');
      final data = response.data as Map<String, dynamic>;
      return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<AuthUser> updateMe({
    String? name,
    String? locale,
    String? timezone,
  }) async {
    try {
      final response = await _apiClient.dio.patch(
        '/auth/me',
        data: {
          if (name != null) 'name': name.trim(),
          if (locale != null) 'locale': locale,
          if (timezone != null) 'timezone': timezone,
        },
      );
      final data = response.data as Map<String, dynamic>;
      return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  Future<void> logout() async {
    try {
      await _apiClient.dio.post('/auth/logout');
    } on DioException {
      // Tetap hapus token lokal meskipun server sudah menganggap sesi tidak aktif.
    } finally {
      await _tokenStorage.clearToken();
    }
  }
}