import 'package:flutter/material.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';

enum UserRole { customer, seller, admin, superAdmin }

extension UserRoleExtension on UserRole {
  String get label {
    return switch (this) {
      UserRole.superAdmin => 'SUPER ADMIN',
      UserRole.admin => 'ADMIN',
      UserRole.seller => 'SELLER',
      UserRole.customer => 'MEMBER',
    };
  }

  bool get isAdmin => this == UserRole.admin || this == UserRole.superAdmin;
  bool get isSeller => this == UserRole.seller;
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({String? authToken}) : _authToken = authToken;

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  String? _authToken;
  UserRole? _role;
  Map<String, dynamic>? _userProfile;

  String? get authToken => _authToken;
  UserRole? get role => _role;
  Map<String, dynamic>? get userProfile => _userProfile;
  bool get isAdmin => role?.isAdmin ?? false;
  bool get isSeller => role?.isSeller ?? false;

  Future<void> setTokens(String accessToken, String refreshToken, {UserRole? role, Map<String, dynamic>? userProfile}) async {
    _authToken = accessToken;
    _role = role;
    _userProfile = userProfile;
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
    _role = null;
    _userProfile = null;
    await _secureStorage.delete(key: 'authToken');
    await _secureStorage.delete(key: 'accessToken');
    await _secureStorage.delete(key: 'refreshToken');
    notifyListeners();
  }

  Future<void> getAuthToken() async {
    final token = await _secureStorage.read(key: 'accessToken') ??
        await _secureStorage.read(key: 'authToken');
    _authToken = token;
    if (token != null) {
      try {
        final response =
            await ApiClient.instance.get<Map<String, dynamic>>('/users/me');
        if (response.data != null) {
          final roles = response.data?['roles'] as List<dynamic>?;
          _role = roles != null
              ? roles.contains('SUPER_ADMIN')
                  ? UserRole.superAdmin
                  : roles.contains('ADMIN')
                      ? UserRole.admin
                      : roles.contains('SELLER')
                          ? UserRole.seller
                          : UserRole.customer
              : UserRole.customer;
          _userProfile = response.data;
        }
      } catch (_) {
        _role = _role ?? UserRole.customer;
      }
    }
    notifyListeners();
  }

  static AuthProvider of(BuildContext context) =>
      Provider.of<AuthProvider>(context, listen: false);
}
