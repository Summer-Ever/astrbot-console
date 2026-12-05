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
  late final AppState _app;
  late final PluginsState _plugins;
  late final LogsState _logs;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>();
    _plugins = PluginsState(_app.api);
    _logs = LogsState(_app.api, onAuthExpired: _app.handleAuthExpired);
    _app.onActiveUrlChanged = _onActiveUrlChanged;
    _loadPlugins();
    _logs.start();
  }

  /// 线路切换后，SSE 仍连着旧地址，需要先停旧流再启动新流。
  void _onActiveUrlChanged() {
    _restartLogs();
  }

  Future<void> _restartLogs() async {
    await _logs.stop();
    if (!mounted) return;
    await _logs.start();
    if (mounted) await _loadPlugins();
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
    context.read<AppState>().onActiveUrlChanged = null;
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
        bottomNavigationBar: _BottomBar(
          index: _index,
          onSelected: (value) => setState(() => _index = value),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelected});

  final int index;
  final ValueChanged<int> onSelected;

  static const _items = [
    (Icons.extension_outlined, Icons.extension_rounded, '插件'),
    (Icons.article_outlined, Icons.article_rounded, '日志'),
    (Icons.settings_outlined, Icons.settings_rounded, '设置'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        gradient: i == index
                            ? LinearGradient(
                                colors: [
                                  scheme.primary.withValues(alpha: 0.16),
                                  const Color(0xFF6366F1)
                                      .withValues(alpha: 0.14),
                                ],
                              )
                            : null,
                        border: Border.all(
                          color: i == index
                              ? scheme.primary.withValues(alpha: 0.35)
                              : Colors.transparent,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            i == index ? _items[i].$2 : _items[i].$1,
                            size: 22,
                            color: i == index
                                ? scheme.primary
                                : (dark
                                    ? scheme.onSurfaceVariant
                                    : scheme.outline),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _items[i].$3,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == index
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: i == index
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
