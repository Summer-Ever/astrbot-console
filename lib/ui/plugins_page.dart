import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../state/plugins_state.dart';
import 'plugin_settings_page.dart';

class PluginsPage extends StatefulWidget {
  const PluginsPage({super.key});

  @override
  State<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends State<PluginsPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final state = context.read<PluginsState>();
    try {
      await state.load();
    } catch (e) {
      if (!mounted) return;
      _toast(e.toString());
    }
  }

  void _toast(String message) {
    if (message.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PluginsState>();
    final plugins = state.plugins;

    return Scaffold(
      appBar: AppBar(
        title: const Text('插件'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: state.loading ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: state.setQuery,
              decoration: InputDecoration(
                isDense: true,
                hintText: '搜索插件名称或描述',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: state.query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          state.setQuery('');
                        },
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text(
                  '共 ${state.plugins.length} 个 · 已启用 ${state.enabledCount}',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: state.loading && plugins.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _refresh,
                    child: plugins.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                              Icon(Icons.extension_off_outlined,
                                  size: 48,
                                  color: Theme.of(context).colorScheme.outline),
                              const SizedBox(height: 12),
                              Center(
                                child: Text(
                                  state.error ?? '没有匹配的插件',
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.outline),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 16),
                            itemCount: plugins.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1, indent: 72),
                            itemBuilder: (context, index) =>
                                _PluginTile(plugin: plugins[index]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PluginTile extends StatelessWidget {
  const _PluginTile({required this.plugin});

  final PluginInfo plugin;

  Future<void> _toggle(BuildContext context, bool value) async {
    final state = context.read<PluginsState>();
    final message = await state.toggle(plugin, value);
    if (!context.mounted) return;
    if (message.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _reload(BuildContext context) async {
    final state = context.read<PluginsState>();
    final message = await state.reload(plugin);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PluginSettingsPage(plugin: plugin),
    ));
  }

  void _showDetail(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(plugin.title,
                    style: Theme.of(sheetContext)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(plugin.id,
                    style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        color: scheme.onSurfaceVariant)),
                const SizedBox(height: 12),
                if (plugin.description.isNotEmpty)
                  Text(plugin.description,
                      style: Theme.of(sheetContext).textTheme.bodyMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('版本 ${plugin.version}')),
                    if (plugin.author.isNotEmpty) Chip(label: Text(plugin.author)),
                    Chip(label: Text(plugin.activated ? '已启用' : '已停用')),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _reload(context);
                        },
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('重载'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _openSettings(context);
                        },
                        icon: const Icon(Icons.tune),
                        label: const Text('设置'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PluginsState>();
    final busy = state.busy.contains(plugin.id);
    final scheme = Theme.of(context).colorScheme;

    return ListTile(
      onTap: () => _showDetail(context),
      leading: CircleAvatar(
        backgroundColor:
            plugin.activated ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        child: Icon(
          Icons.extension,
          color: plugin.activated ? scheme.onPrimaryContainer : scheme.outline,
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              plugin.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            plugin.version,
            style: TextStyle(fontSize: 11, color: scheme.outline),
          ),
        ],
      ),
      subtitle: Text(
        plugin.description.isEmpty ? plugin.id : plugin.description,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: busy
          ? const SizedBox(
              width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : Switch(value: plugin.activated, onChanged: (value) => _toggle(context, value)),
    );
  }
}
