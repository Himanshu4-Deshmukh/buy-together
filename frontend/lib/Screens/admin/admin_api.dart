import '../../core/network/api_client.dart';

abstract interface class AdminApi {
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query});
  Future<void> post(String path, {Object? data});
  Future<void> patch(String path, {Object? data});
}

class ApiAdminApi implements AdminApi {
  const ApiAdminApi();

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final response = await ApiClient.instance.get<Map<String, dynamic>>(
      path,
      query: query,
    );
    return response.data ?? const {};
  }

  @override
  Future<void> post(String path, {Object? data}) async {
    await ApiClient.instance.post(path, data: data);
  }

  @override
  Future<void> patch(String path, {Object? data}) async {
    await ApiClient.instance.patch(path, data: data);
  }
}

const defaultAdminApi = ApiAdminApi();
