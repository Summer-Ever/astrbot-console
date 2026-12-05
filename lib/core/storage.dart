import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppStorage {
  static const _keyServer = 'server_url';
  static const _keyPrimary = 'primary_url';
  static const _keyBackup = 'backup_url';
  static const _keyProbeInterval = 'probe_interval_sec';
  static const _keyUsername = 'username';
  static const _keyRememberPassword = 'remember_password';
  static const _keyThemeMode = 'theme_mode';
  static const _secureToken = 'auth_token';
  static const _securePassword = 'auth_password';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String?> readServerUrl() async => (await _prefs).getString(_keyServer);
  Future<String?> readPrimaryUrl() async =>
      (await _prefs).getString(_keyPrimary);
  Future<String?> readBackupUrl() async => (await _prefs).getString(_keyBackup);
  Future<int> readProbeInterval() async =>
      (await _prefs).getInt(_keyProbeInterval) ?? 30;
  Future<String?> readUsername() async => (await _prefs).getString(_keyUsername);
  Future<bool> readRememberPassword() async =>
      (await _prefs).getBool(_keyRememberPassword) ?? false;
  Future<String?> readThemeMode() async => (await _prefs).getString(_keyThemeMode);

  Future<void> saveConnection({
    required String serverUrl,
    String backupUrl = '',
    required String username,
    required bool rememberPassword,
  }) async {
    final prefs = await _prefs;
    await prefs.setString(_keyServer, serverUrl);
    await prefs.setString(_keyPrimary, serverUrl);
    await prefs.setString(_keyBackup, backupUrl);
    await prefs.setString(_keyUsername, username);
    await prefs.setBool(_keyRememberPassword, rememberPassword);
  }

  Future<void> saveLinks({
    required String primaryUrl,
    required String backupUrl,
  }) async {
    final prefs = await _prefs;
    await prefs.setString(_keyPrimary, primaryUrl);
    await prefs.setString(_keyBackup, backupUrl);
    await prefs.setString(_keyServer, primaryUrl);
  }

  Future<void> saveProbeInterval(int seconds) async =>
      (await _prefs).setInt(_keyProbeInterval, seconds);

  Future<void> saveThemeMode(String mode) async =>
      (await _prefs).setString(_keyThemeMode, mode);

  Future<String?> readToken() async {
    try {
      return await _secure.read(key: _secureToken);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveToken(String token) async {
    try {
      await _secure.write(key: _secureToken, value: token);
    } catch (_) {}
  }

  Future<void> clearToken() async {
    try {
      await _secure.delete(key: _secureToken);
    } catch (_) {}
  }

  Future<String?> readPassword() async {
    try {
      return await _secure.read(key: _securePassword);
    } catch (_) {
      return null;
    }
  }

  Future<void> savePassword(String? password) async {
    try {
      if (password == null || password.isEmpty) {
        await _secure.delete(key: _securePassword);
      } else {
        await _secure.write(key: _securePassword, value: password);
      }
    } catch (_) {}
  }
}
