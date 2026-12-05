import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../state/logs_state.dart';
import 'widgets/brand.dart';
import 'widgets/link_status.dart';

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
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('日志'),
            SizedBox(width: 10),
            LinkStatusChip(),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: SoftIconButton(
              icon: _follow
                  ? Icons.vertical_align_bottom_rounded
                  : Icons.pause_rounded,
              tooltip: _follow ? '停止跟随' : '跟随最新',
              onPressed: () => setState(() => _follow = !_follow),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: SoftIconButton(
              icon: Icons.refresh_rounded,
              tooltip: '重新拉取历史',
              onPressed: state.loadingHistory ? null : state.loadHistory,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SoftIconButton(
              icon: Icons.delete_sweep_outlined,
              tooltip: '清空',
              onPressed: state.clear,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: TextField(
              controller: _search,
              onChanged: state.setQuery,
              decoration: InputDecoration(
                isDense: true,
                hintText: '搜索日志内容',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: state.query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          state.setQuery('');
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                for (final level in const [
                  'ALL',
                  'INFO',
                  'WARNING',
                  'ERROR',
                  'DEBUG'
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _LevelChip(
                      label: level == 'ALL' ? '全部' : level,
                      selected: state.levelFilter == level,
                      onTap: () => state.setLevel(level),
                      color: _levelColor(level, scheme),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Center(
                    child: _LiveBadge(
                      status: state.backfilling ? 'backfilling' : state.liveStatus,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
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
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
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

Color _levelColor(String level, ColorScheme scheme) {
  return switch (level) {
    'ERROR' => scheme.error,
    'WARNING' => const Color(0xFFF59E0B),
    'DEBUG' => scheme.outline,
    'INFO' => kBrandCyan,
    _ => scheme.primary,
  };
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.16)
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.55)
                : scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? color : scheme.onSurfaceVariant,
          ),
        ),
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
      'connected' => (const Color(0xFF22C55E), '实时'),
      'reconnecting' => (const Color(0xFFF59E0B), '重连中'),
      'backfilling' => (const Color(0xFF3B82F6), '轮询补齐'),
      _ => (const Color(0xFF94A3B8), '离线'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 6),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final level = entry.level.toUpperCase();
    final color = switch (level) {
      'ERROR' || 'CRITICAL' => scheme.error,
      'WARNING' || 'WARN' => const Color(0xFFF59E0B),
      'DEBUG' => scheme.outline,
      _ => dark ? const Color(0xFFB7C4DE) : const Color(0xFF33415C),
    };
    final time =
        '${entry.time.hour.toString().padLeft(2, '0')}:${entry.time.minute.toString().padLeft(2, '0')}:${entry.time.second.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow.withValues(alpha: dark ? 0.72 : 0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(color: color.withValues(alpha: 0.85), width: 3),
          top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.25)),
          right: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.25)),
          bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.25)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              time,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                color: scheme.outline,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              entry.text,
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: color,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
