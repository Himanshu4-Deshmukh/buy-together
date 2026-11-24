import 'package:flutter/material.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({String? authToken}) : _authToken = authToken;

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  String? _authToken;

  String? get authToken => _authToken;

  Future<void> setTokens(String accessToken, String refreshToken) async {
    _authToken = accessToken;
    await _secureStorage.write(key: 'accessToken', value: accessToken);
    await _secureStorage.write(key: 'refreshToken', value: refreshToken);
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      if (_authToken != null) await ApiClient.instance.post('/auth/logout');
    } catch (_) {
      // Local credentials must still be cleared if the API cannot be reached.
    }
    _authToken = null;
    await _secureStorage.delete(key: 'authToken');
    await _secureStorage.delete(key: 'accessToken');
    await _secureStorage.delete(key: 'refreshToken');
    notifyListeners();
  }

  Future<void> getAuthToken() async {
    _authToken = await _secureStorage.read(key: 'accessToken') ??
        await _secureStorage.read(key: 'authToken');
    notifyListeners();
  }

  static AuthProvider of(BuildContext context) =>
      Provider.of<AuthProvider>(context, listen: false);
}
