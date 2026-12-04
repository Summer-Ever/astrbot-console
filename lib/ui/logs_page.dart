import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../state/logs_state.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  bool _follow = true;
  int _lastCount = 0;

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _jumpToBottom() {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LogsState>();
    final entries = state.filtered;

    if (_follow && entries.length != _lastCount) {
      _lastCount = entries.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToBottom();
      });
    } else {
      _lastCount = entries.length;
    }

    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('日志'),
        actions: [
          IconButton(
            tooltip: _follow ? '停止跟随' : '跟随最新',
            onPressed: () => setState(() => _follow = !_follow),
            icon: Icon(_follow ? Icons.vertical_align_bottom : Icons.pause_circle_outline),
          ),
          IconButton(
            tooltip: '重新拉取历史',
            onPressed: state.loadingHistory ? null : state.loadHistory,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: '清空',
            onPressed: state.clear,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: TextField(
              controller: _search,
              onChanged: state.setQuery,
              decoration: InputDecoration(
                isDense: true,
                hintText: '搜索日志内容',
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
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final level in const ['ALL', 'INFO', 'WARNING', 'ERROR', 'DEBUG'])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(level == 'ALL' ? '全部' : level),
                      selected: state.levelFilter == level,
                      onSelected: (_) => state.setLevel(level),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Center(child: _LiveBadge(status: state.liveStatus)),
                ),
              ],
            ),
          ),
          Expanded(
            child: state.loadingHistory && entries.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : entries.isEmpty
                    ? Center(
                        child: Text(
                          state.error ?? '暂无日志',
                          style: TextStyle(color: scheme.outline),
                        ),
                      )
                    : NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification is UserScrollNotification) {
                            final atBottom = _scroll.hasClients &&
                                _scroll.position.pixels >=
                                    _scroll.position.maxScrollExtent - 48;
                            if (atBottom != _follow) {
                              setState(() => _follow = atBottom);
                            }
                          }
                          return false;
                        },
                        child: ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.only(bottom: 80),
                          itemCount: entries.length,
                          itemBuilder: (context, index) =>
                              _LogRow(entry: entries[index]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      'connected' => (Colors.green, '实时'),
      'reconnecting' => (Colors.orange, '重连中'),
      _ => (Colors.grey, '离线'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 8, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 12, color: color)),
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (entry.level) {
      'ERROR' || 'CRITICAL' => scheme.error,
      'WARNING' || 'WARN' => Colors.orange.shade700,
      'DEBUG' => scheme.outline,
      _ => scheme.onSurface,
    };
    final time =
        '${entry.time.hour.toString().padLeft(2, '0')}:${entry.time.minute.toString().padLeft(2, '0')}:${entry.time.second.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 3,
            height: 16,
            margin: const EdgeInsets.only(top: 3, right: 8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Text(
            time,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: scheme.outline,
              height: 1.5,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              entry.text,
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: color,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
