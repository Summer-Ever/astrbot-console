import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/models.dart';

class PluginsState extends ChangeNotifier {
  PluginsState(this._api);

  final AstrBotApi _api;

  List<PluginInfo> _all = const [];
  bool loading = false;
  String? error;
  String query = '';
  final Set<String> busy = {};

  List<PluginInfo> get plugins {
    if (query.trim().isEmpty) return _all;
    final q = query.trim().toLowerCase();
    return _all.where((p) {
      return p.id.toLowerCase().contains(q) ||
          p.title.toLowerCase().contains(q) ||
          p.description.toLowerCase().contains(q);
    }).toList();
  }

  int get enabledCount => _all.where((p) => p.activated).length;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final raw = await _api.plugins();
      _all = raw.map(PluginInfo.fromJson).where((p) => p.id.isNotEmpty).toList();
    } on ApiException catch (e) {
      error = e.message;
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  Future<String> toggle(PluginInfo plugin, bool enabled) async {
    if (busy.contains(plugin.id)) return '';
    busy.add(plugin.id);
    final index = _all.indexWhere((p) => p.id == plugin.id);
    if (index >= 0) {
      _all[index] = PluginInfo(
        id: plugin.id,
        displayName: plugin.displayName,
        description: plugin.description,
        version: plugin.version,
        author: plugin.author,
        activated: enabled,
        reserved: plugin.reserved,
      );
    }
    notifyListeners();
    try {
      await _api.setPluginEnabled(plugin.id, enabled);
      return enabled ? '已启用 ${plugin.title}' : '已停用 ${plugin.title}';
    } on ApiException catch (e) {
      if (index >= 0) _all[index] = plugin;
      return e.message;
    } finally {
      busy.remove(plugin.id);
      notifyListeners();
    }
  }

  Future<String> reload(PluginInfo plugin) async {
    if (busy.contains(plugin.id)) return '';
    busy.add(plugin.id);
    notifyListeners();
    try {
      return await _api.reloadPlugin(plugin.id);
    } on ApiException catch (e) {
      return e.message;
    } finally {
      busy.remove(plugin.id);
      notifyListeners();
    }
  }
}
