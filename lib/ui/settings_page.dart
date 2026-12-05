import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import 'widgets/brand.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _ProfileCard(app: app),
          const SizedBox(height: 18),
          const _GroupLabel('连接与线路'),
          _LinksCard(app: app, onEdit: () => _editLinks(context, app)),
          const SizedBox(height: 12),
          _ProbeCard(app: app),
          const SizedBox(height: 18),
          const _GroupLabel('外观'),
          SectionCard(
            child: Column(
              children: [
                _Tile(
                  icon: Icons.palette_outlined,
                  title: '主题',
                  subtitle: switch (app.themeMode) {
                    ThemeMode.light => '浅色',
                    ThemeMode.dark => '深色',
                    ThemeMode.system => '跟随系统',
                  },
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _pickTheme(context, app),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const _GroupLabel('会话'),
          SectionCard(
            child: _Tile(
              icon: Icons.logout_rounded,
              iconColor: scheme.error,
              title: '退出登录',
              titleColor: scheme.error,
              onTap: () => _confirmLogout(context, app),
            ),
          ),
          const SizedBox(height: 18),
          const _GroupLabel('关于'),
          SectionCard(
            child: Column(
              children: [
                const _Tile(
                  icon: Icons.info_outline_rounded,
                  title: 'AstrBot 控制台',
                  subtitle: 'v1.0.6 · 基于 AstrBot v4 /api/v1',
                ),
                Divider(
                  height: 1,
                  indent: 58,
                  color: scheme.outlineVariant.withValues(alpha: 0.4),
                ),
                _Tile(
                  icon: Icons.cloud_outlined,
                  title: '连接方式',
                  subtitle: '局域网直连或 Cloudflare 隧道',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '本应用使用 WebUI 账号密码登录，凭据保存在系统安全存储中。\n支持通过 Cloudflare Tunnel 从外网安全访问。',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                    height: 1.6,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickTheme(BuildContext context, AppState app) async {
    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Text(
                  '主题',
                  style: Theme.of(sheetContext)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              RadioGroup<ThemeMode>(
                groupValue: app.themeMode,
                onChanged: (value) => Navigator.pop(sheetContext, value),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (mode, label, icon) in const [
                      (ThemeMode.system, '跟随系统', Icons.brightness_auto_rounded),
                      (ThemeMode.light, '浅色', Icons.light_mode_rounded),
                      (ThemeMode.dark, '深色', Icons.dark_mode_rounded),
                    ])
                      RadioListTile<ThemeMode>(
                        value: mode,
                        title: Text(label),
                        secondary: Icon(icon),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null) {
      await app.setThemeMode(selected);
    }
  }

  Future<void> _editLinks(BuildContext context, AppState app) async {
    final primary = TextEditingController(text: app.primaryUrl);
    final backup = TextEditingController(text: app.backupUrl);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('编辑链接地址'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: primary,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: '主链接',
                hintText: 'http://192.168.1.8:6185',
                helperText: '一般填内网 IP，优先使用',
                prefixIcon: Icon(Icons.dns_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: backup,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: '备用链接（可选）',
                hintText: 'https://astrbot.ai77.top',
                helperText: '主链接不可达时使用',
                prefixIcon: Icon(Icons.cloud_outlined),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                  ),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('保存'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final newPrimary = primary.text.trim();
    final newBackup = backup.text.trim();
    primary.dispose();
    backup.dispose();
    if (saved != true) return;
    if (newPrimary.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('主链接不能为空')));
      }
      return;
    }
    final error = await app.updateLinks(primary: newPrimary, backup: newBackup);
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          app.linkMode == LinkMode.primary ? '已保存，当前使用主链接' : '已保存，当前使用备用链接',
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('退出后需要重新输入密码连接。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await app.logout();
    }
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final usingBackup = app.linkMode == LinkMode.backup;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            const Color(0xFF6D5BE8),
            kBrandPurple.withValues(alpha: 0.95),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.26),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          const LogoBadge(size: 56, radius: 16),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.username.isEmpty ? '未登录' : app.username,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.link_rounded,
                        size: 13, color: Colors.white.withValues(alpha: 0.8)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        app.serverUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFF6EE7A0),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  app.activeScope.isEmpty
                      ? '在线'
                      : '${app.activeScope} · ${usingBackup ? '备用' : '主线路'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinksCard extends StatelessWidget {
  const _LinksCard({required this.app, required this.onEdit});

  final AppState app;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SectionCard(
      child: Column(
        children: [
          _LinkRow(
            icon: Icons.dns_outlined,
            label: '主链接',
            url: app.primaryUrl,
            active: app.linkMode == LinkMode.primary,
            reachable: app.primaryReachable,
            scheme: scheme,
          ),
          Divider(
            height: 1,
            indent: 58,
            color: scheme.outlineVariant.withValues(alpha: 0.4),
          ),
          _LinkRow(
            icon: Icons.cloud_outlined,
            label: '备用链接',
            url: app.backupUrl,
            active: app.linkMode == LinkMode.backup,
            reachable: app.backupReachable,
            scheme: scheme,
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('编辑链接地址'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.url,
    required this.active,
    required this.reachable,
    required this.scheme,
  });

  final IconData icon;
  final String label;
  final String url;
  final bool active;
  final bool? reachable;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final empty = url.isEmpty;
    final scope = AppState.linkScope(url);
    final dotColor = reachable == null
        ? scheme.outline
        : reachable!
            ? const Color(0xFF22C55E)
            : scheme.error;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: scheme.primary),
      ),
      title: Row(
        children: [
          Text(label,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
          if (scope.isNotEmpty) ...[
            const SizedBox(width: 6),
            _MiniTag(text: scope, color: scheme.onSurfaceVariant),
          ],
          if (active) ...[
            const SizedBox(width: 6),
            _MiniTag(text: '使用中', color: scheme.primary),
          ],
        ],
      ),
      subtitle: Text(
        empty ? '未设置' : url,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          fontFamily: empty ? null : 'monospace',
          color: scheme.onSurfaceVariant,
        ),
      ),
      trailing: empty
          ? null
          : Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: dotColor.withValues(alpha: 0.5),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
    );
  }
}

class _ProbeCard extends StatelessWidget {
  const _ProbeCard({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = app.lastProbeAt;
    final lastText = last == null
        ? '尚未检测'
        : '上次检测 ${last.hour.toString().padLeft(2, '0')}:'
            '${last.minute.toString().padLeft(2, '0')}:'
            '${last.second.toString().padLeft(2, '0')}';
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                Icon(Icons.speed_rounded, size: 19, color: scheme.primary),
                const SizedBox(width: 8),
                const Text('主链接检测间隔',
                    style:
                        TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                const Spacer(),
                Text(
                  '${app.probeIntervalSec} 秒',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
          ),
          Slider(
            value: app.probeIntervalSec.toDouble().clamp(5, 120),
            min: 5,
            max: 120,
            divisions: 23,
            label: '${app.probeIntervalSec}s',
            onChanged: (value) => app.previewProbeInterval(value.round()),
            onChangeEnd: (value) => app.setProbeInterval(value.round()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(
              '切换为备用链接后，按此间隔探测主链接；恢复可达会自动切回。\n'
              '每次仅发送一个轻量请求，切后台时暂停以省电。$lastText',
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: app.probing ? null : () => app.checkLinks(),
                icon: app.probing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded, size: 18),
                label: Text(app.probing ? '检测中…' : '立即检测并切换'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.titleColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: (iconColor ?? scheme.primary).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: iconColor ?? scheme.primary),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14.5,
          color: titleColor,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
