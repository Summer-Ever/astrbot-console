import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';

/// 标题右侧的连接状态胶囊：内网/外网、主/备线路；点按可看地址与线路详情。
class LinkStatusChip extends StatelessWidget {
  const LinkStatusChip({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final backup = app.linkMode == LinkMode.backup;
    final reachable = backup ? app.backupReachable : app.primaryReachable;
    final color = reachable == false ? scheme.error : const Color(0xFF22C55E);
    final scope = app.activeScope;
    final label = '${scope.isEmpty ? '已连接' : scope} · ${backup ? '备用线路' : '主线路'}';

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _showDetail(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 4),
                ],
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    final app = context.read<AppState>();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final scheme = Theme.of(context).colorScheme;
            final backup = app.linkMode == LinkMode.backup;
            final primaryText = switch (app.primaryReachable) {
              true => '可达',
              false => '不可达',
              null => '未检测',
            };
            final backupText = switch (app.backupReachable) {
              true => '可达',
              false => '不可达',
              null => '未检测',
            };
            final lastAt = app.lastProbeAt;
            final lastText = lastAt == null
                ? '尚无记录'
                : '${lastAt.hour.toString().padLeft(2, '0')}:'
                    '${lastAt.minute.toString().padLeft(2, '0')}:'
                    '${lastAt.second.toString().padLeft(2, '0')}';
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '连接状态',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Text(
                          '每 ${app.probeIntervalSec}s 检测',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DetailRow(
                      label: '当前线路',
                      value: '${app.activeScope.isEmpty ? '—' : app.activeScope}'
                          ' · ${backup ? '备用线路' : '主线路'}',
                    ),
                    _DetailRow(label: '当前地址', value: app.serverUrl),
                    _DetailRow(
                      label: '主链接',
                      value: '${app.primaryUrl.isEmpty ? '未设置' : app.primaryUrl}（$primaryText）',
                    ),
                    if (app.backupUrl.isNotEmpty)
                      _DetailRow(
                        label: '备用链接',
                        value: '${app.backupUrl}（$backupText）',
                      ),
                    _DetailRow(label: '上次检测', value: lastText),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: app.probing ? null : () => app.checkLinks(),
                        icon: app.probing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.sync_rounded, size: 18),
                        label: Text(app.probing ? '检测中…' : '立即检测'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
