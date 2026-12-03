import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Single authenticated API client used by repositories/providers, never widgets.
class ApiClient {
  ApiClient(this._storage)
      : dio = Dio(BaseOptions(
          baseUrl: const String.fromEnvironment('API_URL',
              defaultValue: 'http://localhost:5000/api/v1/'),
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 20),
          headers: const {'Content-Type': 'application/json'},
        ));

  final FlutterSecureStorage _storage;
  final Dio dio;
  bool _isRefreshing = false;

  void configure() {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (options.path.startsWith('/')) {
            options.path = options.path.substring(1);
          }
          final token = await _storage.read(key: 'access_token');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final path = error.requestOptions.path;
          final alreadyRetried = error.requestOptions.extra['retried'] == true;

          if (status == 401 &&
              !alreadyRetried &&
              !_isRefreshing &&
              !path.contains('auth/login') &&
              !path.contains('auth/refresh')) {
            final refreshToken = await _storage.read(key: 'refresh_token');
            if (refreshToken != null && refreshToken.isNotEmpty) {
              _isRefreshing = true;
              try {
                final refreshDio = Dio(BaseOptions(baseUrl: dio.options.baseUrl));
                final res = await refreshDio.post('auth/refresh', data: {
                  'refreshToken': refreshToken,
                });
                final data = res.data['data'] as Map<String, dynamic>;
                final newAccess = data['accessToken'] as String;
                final newRefresh = data['refreshToken'] as String;
                await _storage.write(key: 'access_token', value: newAccess);
                await _storage.write(key: 'refresh_token', value: newRefresh);

                final retryOptions = error.requestOptions;
                retryOptions.extra['retried'] = true;
                retryOptions.headers['Authorization'] = 'Bearer $newAccess';
                final retryRes = await dio.fetch(retryOptions);
                return handler.resolve(retryRes);
              } catch (_) {
                await _storage.deleteAll();
              } finally {
                _isRefreshing = false;
              }
            }
          }
          handler.next(error);
        },
      ),
    );
  }
}
