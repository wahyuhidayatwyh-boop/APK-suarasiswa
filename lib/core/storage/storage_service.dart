import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _keyToken = 'auth_token';
  static const String _keyTokenFallback = 'auth_token_fallback';
  static const String _keyActiveSchoolId = 'active_school_id';
  static const String _keyOnboardingCompleted = 'onboarding_completed';
  static const String _keyUserData = 'user_data';

  final FlutterSecureStorage _secureStorage;
  final SharedPreferences _prefs;

  StorageService({
    required FlutterSecureStorage secureStorage,
    required SharedPreferences prefs,
  })  : _secureStorage = secureStorage,
        _prefs = prefs;

  // Secure Token with safe fallback for Android Keystore/ROM issues
  Future<void> saveAuthToken(String token) async {
    try {
      await _secureStorage.write(key: _keyToken, value: token);
    } catch (_) {
      // Fallback if Android Keystore fails on certain devices
    }
    await _prefs.setString(_keyTokenFallback, token);
  }

  Future<String?> getAuthToken() async {
    try {
      final secureToken = await _secureStorage.read(key: _keyToken);
      if (secureToken != null && secureToken.isNotEmpty) {
        return secureToken;
      }
    } catch (_) {
      // Corrupted Keystore entry (e.g., AEADBadTagException) — clear safely
      try {
        await _secureStorage.deleteAll();
      } catch (_) {}
    }
    return _prefs.getString(_keyTokenFallback);
  }

  Future<void> clearAuthToken() async {
    try {
      await _secureStorage.delete(key: _keyToken);
    } catch (_) {}
    await _prefs.remove(_keyTokenFallback);
  }

  // Active School Context
  Future<void> saveActiveSchoolId(String schoolId) async {
    await _prefs.setString(_keyActiveSchoolId, schoolId);
  }

  String? getActiveSchoolId() {
    return _prefs.getString(_keyActiveSchoolId);
  }

  // Cached User JSON
  Future<void> saveUserData(String jsonString) async {
    await _prefs.setString(_keyUserData, jsonString);
  }

  String? getUserData() {
    return _prefs.getString(_keyUserData);
  }

  // Onboarding Status
  Future<void> setOnboardingCompleted(bool value) async {
    await _prefs.setBool(_keyOnboardingCompleted, value);
  }

  bool isOnboardingCompleted() {
    return _prefs.getBool(_keyOnboardingCompleted) ?? false;
  }

  // Clear all session data on logout
  Future<void> clearAll() async {
    try {
      await _secureStorage.deleteAll();
    } catch (_) {}
    await _prefs.remove(_keyTokenFallback);
    await _prefs.remove(_keyActiveSchoolId);
    await _prefs.remove(_keyUserData);
  }
}
