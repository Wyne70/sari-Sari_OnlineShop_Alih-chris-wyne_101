// lib/providers/auth_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import '../services/mongodb_service.dart';

class AuthProvider extends ChangeNotifier {
  Map<String, dynamic>? _currentUser;
  bool _isLoading = false;
  bool _disposed = false;
  String? _errorMessage;
  final MongoDBService _mongoService = MongoDBService();

  Map<String, dynamic>? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _currentUser != null;

  /// Source-of-truth role from the currently loaded user.
  /// Do NOT rely on SharedPreferences directly for role decisions.
  bool get isOwner => _currentUser?['role'] == 'owner';
  bool get isCustomer => _currentUser?['role'] == 'customer';
  String get userId => _currentUser?['id'] ?? '';
  String? get errorMessage => _errorMessage;

  Future<bool> register(Map<String, dynamic> userData,
      {Map<String, dynamic>? shopData}) async {
    if (_disposed) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      print('📝 Registering: ${userData['email']}');

      final existing =
          await DatabaseHelper.instance.getUserByEmail(userData['email']);
      if (existing != null) {
        print('❌ User already exists: ${userData['email']}');
        _errorMessage =
            'User already exists with this email. Please sign in instead.';
        _setLoading(false);
        return false;
      }

      final userId = DateTime.now().millisecondsSinceEpoch.toString();
      userData['id'] = userId;
      userData['created_at'] = DateTime.now().toIso8601String();

      final userForDb = {
        'id': userData['id'],
        'email': userData['email'],
        'password': userData['password'],
        'full_name': userData['full_name'],
        'phone_number': userData['phone_number'] ?? '',
        'role': userData['role'],
        'created_at': userData['created_at'],
      };

      final result = await DatabaseHelper.instance.insertUser(userForDb);

      if (result > 0) {
        _currentUser = userForDb;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_id', userId);
        await prefs.setString('user_email', userData['email']);
        await prefs.setString('user_name', userData['full_name']);
        await prefs.setString('user_role', userData['role']);
        await prefs.setBool('is_logged_in', true);

        if (userData['role'] == 'owner' && shopData != null) {
          final shopProfile = {
            'id': userId,
            'shop_name': shopData['shop_name'] ?? 'My Store',
            'description': shopData['shop_description'] ?? '',
            'address': shopData['shop_address'] ?? '',
            'phone': userData['phone_number'] ?? '',
            'email': userData['email'],
            'is_open': 1,
            'rating': 0,
            'total_reviews': 0,
            'total_followers': 0,
            'updated_at': DateTime.now().toIso8601String(),
          };
          await DatabaseHelper.instance.insertOrUpdateShopProfile(shopProfile);
          print('✅ Shop profile saved for owner');
        }

        print('✅ Registration successful locally: ${userData['email']}');

        await _mongoService.init();
        if (await _mongoService.connect()) {
          final onlineSuccess = await _mongoService.registerUser(userData);
          if (onlineSuccess) {
            print('✅ Also registered online: ${userData['email']}');
          } else {
            print('⚠️ Will sync later: ${userData['email']}');
          }
        } else {
          print('⚠️ Offline mode - will sync when online');
        }

        _setLoading(false);
        _safeNotify();
        return true;
      }

      _errorMessage = 'Registration failed. Please try again.';
      _setLoading(false);
      return false;
    } catch (e) {
      print('❌ Register error: $e');
      _errorMessage = 'Network error: ${e.toString()}';
      _setLoading(false);
      return false;
    }
  }

  Future<bool> login(String email, String password) async {
    if (_disposed) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      print('🔐 Login attempt: $email');

      // Prevent “stuck loading” if SQLite query hangs.
      final user = await DatabaseHelper.instance
          .getUserByEmail(email)
          .timeout(const Duration(seconds: 8));

      if (user != null && user['password'] == password) {
        _currentUser = user;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_id', user['id']);
        await prefs.setString('user_email', user['email']);
        await prefs.setString('user_name', user['full_name']);
        await prefs.setString('user_role', user['role']);
        await prefs.setBool('is_logged_in', true);

        print('✅ Login successful: $email');
        _setLoading(false);
        _safeNotify();
        return true;
      }

      print('❌ Login failed: $email');
      _errorMessage = user == null
          ? 'Email not found. Please register first.'
          : 'Invalid password. Please try again.';
      _setLoading(false);
      return false;
    } catch (e) {
      // Dart’s TimeoutException comes from dart:async, but some projects
      // may not import it. Use a string check to avoid build failure.
      if (e.toString().toLowerCase().contains('timeout')) {
        print('❌ Login timeout: ${e.toString()}');
        _errorMessage = 'Login took too long. Please try again.';
        _setLoading(false);
        return false;
      }

      print('❌ Login error: $e');

      _errorMessage = 'Network error: ${e.toString()}';
      _setLoading(false);
      return false;
    }
  }

  Future<void> logout() async {
    if (_disposed) return;

    // Clear all persisted auth-related data.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_id');
    await prefs.remove('user_email');
    await prefs.remove('user_name');
    await prefs.remove('user_role');

    // If your project later adds tokens, clear them here too.
    await prefs.remove('auth_token');
    await prefs.remove('mongo_token');

    await prefs.setBool('is_logged_in', false);

    // Reset in-memory auth state immediately.
    _currentUser = null;
    _errorMessage = null;
    _safeNotify();
  }

  Future<void> loadStoredUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('is_logged_in') ?? false;

      if (isLoggedIn) {
        final userId = prefs.getString('user_id');
        if (userId != null) {
          final user = await DatabaseHelper.instance.getUserById(userId);
          if (user != null) {
            _currentUser = user;
            print('✅ Loaded stored user: ${user['email']}');
            _safeNotify();
          } else {
            await prefs.setBool('is_logged_in', false);
          }
        }
      }
    } catch (e) {
      print('❌ Load stored user error: $e');
    }
  }

  Future<bool> updateProfile(Map<String, dynamic> profileData) async {
    if (_disposed) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      await DatabaseHelper.instance
          .updateUser(_currentUser!['id'], profileData);
      _currentUser!.addAll(profileData);
      _setLoading(false);
      _safeNotify();
      return true;
    } catch (e) {
      print('❌ Update profile error: $e');
      _errorMessage = 'Failed to update profile: ${e.toString()}';
      _setLoading(false);
      return false;
    }
  }

  Future<bool> changePassword(
      String currentPassword, String newPassword) async {
    if (_disposed) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      if (_currentUser!['password'] != currentPassword) {
        _errorMessage = 'Current password is incorrect';
        _setLoading(false);
        return false;
      }

      await DatabaseHelper.instance
          .updateUser(_currentUser!['id'], {'password': newPassword});
      _currentUser!['password'] = newPassword;
      _setLoading(false);
      _safeNotify();
      return true;
    } catch (e) {
      print('❌ Change password error: $e');
      _errorMessage = 'Failed to change password: ${e.toString()}';
      _setLoading(false);
      return false;
    }
  }

  Future<bool> updateUserRole(String userId, String newRole) async {
    if (_disposed) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      await DatabaseHelper.instance.updateUser(userId, {'role': newRole});
      if (_currentUser != null && _currentUser!['id'] == userId) {
        _currentUser!['role'] = newRole;
      }
      _setLoading(false);
      _safeNotify();
      return true;
    } catch (e) {
      print('❌ Update role error: $e');
      _errorMessage = 'Failed to update role: ${e.toString()}';
      _setLoading(false);
      return false;
    }
  }

  Future<bool> deleteAccount() async {
    if (_disposed) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      await DatabaseHelper.instance.deleteUser(_currentUser!['id']);
      await logout();
      _setLoading(false);
      _safeNotify();
      return true;
    } catch (e) {
      print('❌ Delete account error: $e');
      _errorMessage = 'Failed to delete account: ${e.toString()}';
      _setLoading(false);
      return false;
    }
  }

  void clearError() {
    if (!_disposed) {
      _errorMessage = null;
      _safeNotify();
    }
  }

  void _setLoading(bool loading) {
    if (_disposed) return;
    _isLoading = loading;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed && hasListeners) {
      try {
        notifyListeners();
      } catch (e) {}
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _currentUser = null;
    _errorMessage = null;
    super.dispose();
  }
}
