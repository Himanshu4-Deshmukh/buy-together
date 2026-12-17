import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:async';

/// Base host only (no /api/v1 suffix). Override when testing against a local backend.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://buy-together-6x2l.onrender.com',
);

class ApiClient {
  static const _sessionApiBaseKey = 'sessionApiBaseUrl';
  Future<Map<String, String>>? _refreshFuture;
  String? _refreshSourceToken;
  void Function()? onSessionExpired;

  ApiClient._() {
    dio = Dio(
      BaseOptions(
        baseUrl: apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        contentType: Headers.jsonContentType,
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'accessToken');
          if (token != null) options.headers['Authorization'] = 'Bearer $token';
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          if (request.path.contains('/auth/')) {
            handler.next(error);
            return;
          }
          if (error.response?.statusCode != 401) {
            handler.next(error);
            return;
          }
          if (request.extra['refreshAttempted'] == true) {
            await _expireSession();
            handler.next(error);
            return;
          }
          final refreshToken = await _storage.read(key: 'refreshToken');
          if (refreshToken == null) {
            await _expireSession();
            handler.next(error);
            return;
          }
          late final Map<String, String> tokens;
          if (_refreshFuture == null || _refreshSourceToken != refreshToken) {
            _refreshSourceToken = refreshToken;
            _refreshFuture = _rotateTokens(refreshToken);
          }
          final sharedRefresh = _refreshFuture!;
          try {
            tokens = await sharedRefresh;
          } catch (_) {
            await _expireSession();
            handler.next(error);
            return;
          }
          try {
            final access = tokens['accessToken']!;
            request.headers['Authorization'] = 'Bearer $access';
            request.extra['refreshAttempted'] = true;
            handler.resolve(await dio.fetch(request));
          } catch (retryError) {
            if (retryError is DioException &&
                retryError.response?.statusCode == 401) {
              await _expireSession();
            }
            handler.next(error);
          }
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  late final Dio dio;

  Future<String?> readAccessToken() => _storage.read(key: 'accessToken');

  Future<void> prepareSessionForCurrentApi() async {
    final savedBase = await _storage.read(key: _sessionApiBaseKey);
    if (savedBase != apiBaseUrl) {
      await _storage.delete(key: 'accessToken');
      await _storage.delete(key: 'refreshToken');
      await _storage.delete(key: 'authToken');
      await _storage.write(key: _sessionApiBaseKey, value: apiBaseUrl);
    }
  }

  Future<void> rememberCurrentApiForSession() =>
      _storage.write(key: _sessionApiBaseKey, value: apiBaseUrl);

  Future<void> _expireSession() async {
    await _storage.delete(key: 'accessToken');
    await _storage.delete(key: 'refreshToken');
    await _storage.delete(key: 'authToken');
    onSessionExpired?.call();
  }

  Future<Map<String, String>> _rotateTokens(String refreshToken) async {
    final refreshDio = Dio(BaseOptions(baseUrl: apiBaseUrl));
    final start = DateTime.now();
    final response = await refreshDio.post(
      '/api/v1/auth/refresh',
      data: {'refreshToken': refreshToken},
    );
    final diff = DateTime.now().difference(start);
    print('TIMING: api-rotate-tokens-ms=${diff.inMilliseconds}');
    final access = response.data['accessToken'] as String;
    final rotated = response.data['refreshToken'] as String;
    await _storage.write(key: 'accessToken', value: access);
    await _storage.write(key: 'refreshToken', value: rotated);
    return {'accessToken': access, 'refreshToken': rotated};
  }

  String _path(String path) =>
      '/api/v1/${path.replaceFirst(RegExp(r'^/+'), '')}';

  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? query}) async {
    final start = DateTime.now();
    final Response<T> response = await dio.get<T>(_path(path), queryParameters: query);
    final diff = DateTime.now().difference(start);
    print('TIMING: api-get-${_path(path)}-ms=${diff.inMilliseconds}');
    return response;
  }

  Future<Response<T>> post<T>(String path, {Object? data}) async {
    final start = DateTime.now();
    final Response<T> response = await dio.post<T>(_path(path), data: data);
    final diff = DateTime.now().difference(start);
    print('TIMING: api-post-${_path(path)}-ms=${diff.inMilliseconds}');
    return response;
  }
  Future<Response<List<int>>> getBytes(String path, {Map<String, dynamic>? query}) => dio.get<List<int>>(
        _path(path),
        queryParameters: query,
        options: Options(responseType: ResponseType.bytes),
      );

  Future<Response<T>> post<T>(String path, {Object? data}) =>
      dio.post<T>(_path(path), data: data);

  Future<Response<T>> patch<T>(String path, {Object? data}) async {
    final start = DateTime.now();
    final Response<T> response = await dio.patch<T>(_path(path), data: data);
    final diff = DateTime.now().difference(start);
    print('TIMING: api-patch-${_path(path)}-ms=${diff.inMilliseconds}');
    return response;
  }

  Future<Response<T>> delete<T>(String path, {Object? data}) async {
    final start = DateTime.now();
    final Response<T> response = await dio.delete<T>(_path(path), data: data);
    final diff = DateTime.now().difference(start);
    print('TIMING: api-delete-${_path(path)}-ms=${diff.inMilliseconds}');
    return response;
  }

  Future<Response<T>> uploadFile<T>(
    String path, {
    required List<int> bytes,
    required String filename,
    String fieldName = 'file',
  }) async {
    final start = DateTime.now();
    final body = FormData.fromMap({
      fieldName: MultipartFile.fromBytes(bytes, filename: filename),
    });
    final response = await dio.post<T>(
      _path(path),
      data: body,
      options: Options(contentType: Headers.multipartFormDataContentType),
    );
    final diff = DateTime.now().difference(start);
    print('TIMING: api-uploadfile-${_path(path)}-ms=${diff.inMilliseconds}');
    return response;
  }

  Future<Response<T>> uploadFiles<T>(
    String path, {
    required Map<String, MapEntry<String, List<int>>> files,
    Map<String, dynamic> fields = const {},
  }) {
    final body = FormData.fromMap({
      ...fields,
      for (final entry in files.entries)
        entry.key: MultipartFile.fromBytes(
          entry.value.value,
          filename: entry.value.key,
        ),
    });
    return dio.post<T>(
      _path(path),
      data: body,
      options: Options(contentType: Headers.multipartFormDataContentType),
    );
  }

  Future<List<dynamic>> list(String path, {Map<String, dynamic>? query}) async {
    final start = DateTime.now();
    final Response<dynamic> response = await get<dynamic>(path, query: query);
    final diff = DateTime.now().difference(start);
    print('TIMING: api-list-${_path(path)}-ms=${diff.inMilliseconds}');
    final data = response.data;
    if (data is List) return data;
    if (data is Map<String, dynamic> && data['items'] is List) {
      return data['items'] as List<dynamic>;
    }
    return const [];
  }
}
