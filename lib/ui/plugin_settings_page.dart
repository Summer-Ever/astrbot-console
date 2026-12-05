import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/models.dart';
import '../state/app_state.dart';

class PluginSettingsPage extends StatefulWidget {
  const PluginSettingsPage({super.key, required this.plugin});

  final PluginInfo plugin;

  @override
  State<PluginSettingsPage> createState() => _PluginSettingsPageState();
}

class _PluginSettingsPageState extends State<PluginSettingsPage> {
  final Map<String, TextEditingController> _controllers = {};
  Map<String, dynamic>? _config;
  Map<String, dynamic> _schemaItems = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<AppState>().api;
    try {
      final result = await api.pluginConfig(widget.plugin.id);
      if (!mounted) return;
      setState(() {
        _config = jsonDecode(jsonEncode(result.config)) as Map<String, dynamic>;
        _schemaItems = result.schemaItems;
        _buildControllers();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  void _buildControllers() {
    for (final entry in _controllers.entries) {
      entry.value.dispose();
    }
    _controllers.clear();
    for (final entry in _schemaItems.entries) {
      final schema = entry.value is Map ? entry.value as Map : const {};
      final type = (schema['type'] ?? 'string').toString();
      if (type == 'string' || type == 'int' || type == 'float') {
        final value = _config?[entry.key] ?? schema['default'] ?? '';
        _controllers[entry.key] = TextEditingController(text: value.toString());
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _isSensitive(String key, Map schema) {
    final text =
        '$key ${schema['description'] ?? ''} ${schema['hint'] ?? ''}'.toLowerCase();
    return text.contains('password') ||
        text.contains('secret') ||
        text.contains('token') ||
        text.contains('api_key') ||
        text.contains('cookie');
  }

  void _applyTextFields() {
    for (final entry in _controllers.entries) {
      final schema = _schemaItems[entry.key];
      final type = schema is Map ? (schema['type'] ?? 'string').toString() : 'string';
      final text = entry.value.text;
      if (type == 'int') {
        _config![entry.key] = int.tryParse(text.trim()) ?? schema?['default'];
      } else if (type == 'float') {
        _config![entry.key] = double.tryParse(text.trim()) ?? schema?['default'];
      } else {
        _config![entry.key] = text;
      }
    }
  }

  Future<void> _save() async {
    if (_saving || _config == null) return;
    _applyTextFields();
    setState(() => _saving = true);
    try {
      final message = await context
          .read<AppState>()
          .api
          .savePluginConfig(widget.plugin.id, _config!);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('保存失败：${e.message}')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.plugin.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: _saving
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  )
                : FilledButton(
                    onPressed: _loading ? null : _save,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(72, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    child: const Text('保存'),
                  ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : _buildForm(),
    );
  }

  Widget _buildForm() {
    if (_schemaItems.isEmpty) {
      return const Center(child: Text('该插件没有可配置项'));
    }
    final entries = _schemaItems.entries.toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final schema = entry.value is Map
            ? (entry.value as Map).cast<String, dynamic>()
            : <String, dynamic>{};
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _FieldCard(child: _buildField(entry.key, schema)),
        );
      },
    );
  }

  Widget _buildField(String key, Map<String, dynamic> schema) {
    final type = (schema['type'] ?? 'string').toString();
    final description = (schema['description'] ?? key).toString();
    final hint = schema['hint']?.toString();
    final value = _config![key] ?? schema['default'];

    switch (type) {
      case 'bool':
        return SwitchListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 2, 10, 2),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            description,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          subtitle: hint == null
              ? null
              : Text(hint,
                  style: const TextStyle(fontSize: 12, height: 1.45)),
          value: value == true,
          onChanged: (v) => setState(() => _config![key] = v),
        );
      case 'string':
        final options = schema['options'];
        if (options is List && options.isNotEmpty) {
          final labels = schema['labels'];
          final values = options.map((e) => e.toString()).toList();
          final current = value?.toString() ?? '';
          final selected = values.contains(current) ? current : values.first;
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: DropdownButtonFormField<String>(
              initialValue: selected,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: description,
                helperText: hint,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (var i = 0; i < values.length; i++)
                  DropdownMenuItem(
                    value: values[i],
                    child: Text(
                      labels is List && i < labels.length
                          ? labels[i].toString()
                          : values[i],
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _config![key] = v),
            ),
          );
        }
        final controller = _controllers[key];
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: TextField(
            controller: controller,
            obscureText: _isSensitive(key, schema),
            decoration: InputDecoration(
              labelText: description,
              helperText: hint,
              border: const OutlineInputBorder(),
            ),
          ),
        );
      case 'text':
        final controller = _controllers[key] ??= TextEditingController(
          text: value?.toString() ?? '',
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: TextField(
            controller: controller,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: description,
              helperText: hint,
              border: const OutlineInputBorder(),
            ),
          ),
        );
      case 'int':
      case 'float':
        final controller = _controllers[key] ??=
            TextEditingController(text: value?.toString() ?? '');
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(
                decimal: type == 'float', signed: true),
            decoration: InputDecoration(
              labelText: description,
              helperText: hint,
              border: const OutlineInputBorder(),
            ),
          ),
        );
      case 'list':
        return ListTile(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(description,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(
            _listPreview(value),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editJsonValue(key, value, listMode: true),
        );
      case 'file':
        return ListTile(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(description,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(
            '${value ?? '（未设置）'}\n文件类配置请在 WebUI 中上传',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          enabled: false,
        );
      default:
        return ListTile(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(description,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(
            _jsonPreview(value),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.data_object),
          onTap: () => _editJsonValue(key, value),
        );
    }
  }

  String _listPreview(dynamic value) {
    if (value is List) {
      if (value.isEmpty) return '（空）';
      return value.take(5).map((e) => e.toString()).join('、') +
          (value.length > 5 ? ' …' : '');
    }
    return value?.toString() ?? '（空）';
  }

  String _jsonPreview(dynamic value) {
    try {
      final text = const JsonEncoder.withIndent('  ').convert(value);
      return text.length > 120 ? '${text.substring(0, 120)}…' : text;
    } catch (_) {
      return value?.toString() ?? '';
    }
  }

  Future<void> _editJsonValue(String key, dynamic value, {bool listMode = false}) async {
    final isStringList = listMode &&
        value is List &&
        value.every((element) => element is String);
    final initial = isStringList
        ? value.join('\n')
        : const JsonEncoder.withIndent('  ').convert(value);
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('编辑 $key'),
        content: SizedBox(
          width: 560,
          child: TextField(
            controller: controller,
            maxLines: 12,
            minLines: 6,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              helperText: isStringList ? '每行一个条目' : 'JSON 格式',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (result == null) return;
    try {
      final parsed = isStringList
          ? result
              .split('\n')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : jsonDecode(result);
      setState(() => _config![key] = parsed);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('格式错误：$e')));
    }
  }
}


class _FieldCard extends StatelessWidget {
  const _FieldCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: child,
    );
  }
}
