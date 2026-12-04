import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../state/app_state.dart';
import '../state/logs_state.dart';
import '../state/plugins_state.dart';
import 'logs_page.dart';
import 'plugins_page.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final PluginsState _plugins;
  late final LogsState _logs;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _plugins = PluginsState(app.api);
    _logs = LogsState(app.api, onAuthExpired: app.handleAuthExpired);
    _loadPlugins();
    _logs.start();
  }

  Future<void> _loadPlugins() async {
    try {
      await _plugins.load();
    } on AuthExpiredException {
      if (!mounted) return;
      context.read<AppState>().handleAuthExpired();
    } on ApiException {
      // 错误已保存在 state，由页面展示
    }
  }

  @override
  void dispose() {
    _logs.stop();
    _logs.dispose();
    _plugins.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _plugins),
        ChangeNotifierProvider.value(value: _logs),
      ],
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: const [PluginsPage(), LogsPage(), SettingsPage()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (value) => setState(() => _index = value),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.extension_outlined),
              selectedIcon: Icon(Icons.extension),
              label: '插件',
            ),
            NavigationDestination(
              icon: Icon(Icons.article_outlined),
              selectedIcon: Icon(Icons.article),
              label: '日志',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: '设置',
            ),
          ],
        ),
      ),
    );
  }
}
