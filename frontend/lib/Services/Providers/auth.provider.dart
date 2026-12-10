import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../core/network/workflow_realtime_client.dart';

enum UserRole {
  customer,
  seller,
  admin,
  superAdmin,
  automobileAdmin,
  automobileDealer,
}

extension UserRoleExtension on UserRole {
  String get label {
    return switch (this) {
      UserRole.superAdmin => 'SUPER ADMIN',
      UserRole.admin => 'ADMIN',
      UserRole.seller => 'SELLER',
      UserRole.automobileAdmin => 'AUTOMOBILE ADMIN',
      UserRole.automobileDealer => 'AUTOMOBILE DEALER',
      UserRole.customer => 'MEMBER',
    };
  }

  bool get isAdmin => this == UserRole.admin || this == UserRole.superAdmin;
  bool get isSeller => this == UserRole.seller;
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({String? authToken, this.profileLoader})
      : _authToken = authToken {
    ApiClient.instance.onSessionExpired = _handleSessionExpired;
  }

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final Future<Map<String, dynamic>?> Function()? profileLoader;
  String? _authToken;
  UserRole? _role;
  Map<String, dynamic>? _userProfile;
  bool _isLoading = true;

  String? get authToken => _authToken;
  UserRole? get role => _role;
  Map<String, dynamic>? get userProfile => _userProfile;
  bool get isLoading => _isLoading;
  String get roleLabel => _role?.label ?? 'MEMBER';
  bool get isAdmin => role?.isAdmin ?? false;
  bool get isSeller => role?.isSeller ?? false;
  bool get canManageAutomobileBookings {
    final roles = _userProfile?['roles'];
    return roles is List &&
        (roles.contains('AUTOMOBILE_ADMIN') ||
            roles.contains('AUTOMOBILE_DEALER'));
  }

  void _handleSessionExpired() {
    WorkflowRealtimeClient.instance.disconnect();
    _authToken = null;
    _role = null;
    _userProfile = null;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> setTokens(
    String accessToken,
    String refreshToken, {
    UserRole? role,
    Map<String, dynamic>? userProfile,
  }) async {
    _isLoading = true;
    _authToken = accessToken;
    _userProfile = userProfile;
    _role = role ?? _roleFromProfile(userProfile) ?? _role;
    await _secureStorage.write(key: 'accessToken', value: accessToken);
    await _secureStorage.write(key: 'refreshToken', value: refreshToken);
    await refreshProfile();
  }

  Future<void> logout() async {
    try {
      if (_authToken != null) await ApiClient.instance.post('/auth/logout');
    } catch (_) {
      // Local credentials must still be cleared if the API cannot be reached.
    }
    _authToken = null;
    WorkflowRealtimeClient.instance.disconnect();
    _role = null;
    _userProfile = null;
    _isLoading = false;
    await _secureStorage.delete(key: 'authToken');
    await _secureStorage.delete(key: 'accessToken');
    await _secureStorage.delete(key: 'refreshToken');
    notifyListeners();
  }

  Future<void> getAuthToken() async {
    _isLoading = true;
    notifyListeners();
    try {
      _authToken = await _secureStorage.read(key: 'accessToken') ??
          await _secureStorage.read(key: 'authToken');
    } catch (_) {
      _authToken = null;
    }
    if (_authToken == null) {
      _role = null;
      _userProfile = null;
      _isLoading = false;
      notifyListeners();
      return;
    }
    await refreshProfile();
  }

  Future<void> refreshProfile() async {
    _isLoading = true;
    notifyListeners();
    try {
      final profile = profileLoader != null
          ? await profileLoader!()
          : (await ApiClient.instance.get<Map<String, dynamic>>(
              '/users/me',
            ))
              .data;
      if (profile != null) {
        _userProfile = profile;
        _role = _roleFromProfile(profile) ?? _role ?? UserRole.customer;
      } else {
        _role ??= UserRole.customer;
      }
    } catch (error) {
      if (error is DioException && error.response?.statusCode == 401) {
        _authToken = null;
        _role = null;
        _userProfile = null;
        await _secureStorage.delete(key: 'accessToken');
        await _secureStorage.delete(key: 'refreshToken');
        await _secureStorage.delete(key: 'authToken');
      } else {
        _role ??= UserRole.customer;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static AuthProvider of(BuildContext context) =>
      Provider.of<AuthProvider>(context, listen: false);

  static UserRole? _roleFromProfile(Map<String, dynamic>? profile) {
    final roles = profile?['roles'] as List<dynamic>? ?? const [];
    if (roles.contains('SUPER_ADMIN')) return UserRole.superAdmin;
    if (roles.contains('ADMIN')) return UserRole.admin;
    if (roles.contains('AUTOMOBILE_ADMIN')) return UserRole.automobileAdmin;
    if (roles.contains('AUTOMOBILE_DEALER')) return UserRole.automobileDealer;
    if (roles.contains('SELLER')) return UserRole.seller;
    if (roles.contains('CUSTOMER')) return UserRole.customer;
    return null;
  }
}
