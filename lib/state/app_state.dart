import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/storage.dart';

enum ConnectionStatus { idle, checking, connected }

class AppState extends ChangeNotifier {
  AppState() {
    api = AstrBotApi();
  }

  late final AstrBotApi api;
  final AppStorage storage = AppStorage();

  ConnectionStatus status = ConnectionStatus.idle;
  String serverUrl = '';
  String username = '';
  String? error;
  ThemeMode themeMode = ThemeMode.system;

  bool get isConnected => status == ConnectionStatus.connected;

  Future<void> init() async {
    status = ConnectionStatus.checking;
    notifyListeners();

    final savedMode = await storage.readThemeMode();
    themeMode = switch (savedMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    serverUrl = await storage.readServerUrl() ?? '';
    username = await storage.readUsername() ?? '';
    final token = await storage.readToken();
    if (serverUrl.isEmpty || token == null || token.isEmpty) {
      status = ConnectionStatus.idle;
      notifyListeners();
      return;
    }

    api
      ..baseUrl = serverUrl
      ..token = token;
    try {
      await api.plugins();
      status = ConnectionStatus.connected;
    } on AuthExpiredException {
      await storage.clearToken();
      status = ConnectionStatus.idle;
    } catch (_) {
      status = ConnectionStatus.idle;
      error = '无法连接到上次的服务器，请检查网络后重试';
    }
    notifyListeners();
  }

  Future<bool> login({
    required String serverUrl,
    required String username,
    required String password,
    String? totpCode,
    required bool rememberPassword,
  }) async {
    error = null;
    status = ConnectionStatus.checking;
    notifyListeners();
    final normalized = AstrBotApi.normalizeBaseUrl(serverUrl);
    api
      ..baseUrl = normalized
      ..token = '';
    try {
      final token =
          await api.login(username: username, password: password, totpCode: totpCode);
      this.serverUrl = normalized;
      this.username = username.trim();
      await storage.saveConnection(
        serverUrl: normalized,
        username: this.username,
        rememberPassword: rememberPassword,
      );
      await storage.saveToken(token);
      await storage.savePassword(rememberPassword ? password : null);
      status = ConnectionStatus.connected;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      error = e.message;
      status = ConnectionStatus.idle;
      notifyListeners();
      return false;
    } catch (e) {
      error = '登录失败：$e';
      status = ConnectionStatus.idle;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await storage.clearToken();
    await storage.savePassword(null);
    api.token = '';
    status = ConnectionStatus.idle;
    error = null;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await storage.saveThemeMode(switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    notifyListeners();
  }

  void handleAuthExpired() {
    if (status == ConnectionStatus.connected) {
      status = ConnectionStatus.idle;
      error = '登录已失效，请重新登录';
      storage.clearToken();
      notifyListeners();
    }
  }
}
