import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import 'widgets/brand.dart';

class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key});

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _server;
  late final TextEditingController _backup;
  late final TextEditingController _username;
  final _password = TextEditingController();
  final _totp = TextEditingController();
  bool _remember = true;
  bool _showPassword = false;
  bool _showTotp = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _server = TextEditingController(
      text: app.primaryUrl.isNotEmpty
          ? app.primaryUrl
          : 'http://192.168.1.8:6185',
    );
    _backup = TextEditingController(text: app.backupUrl);
    _username = TextEditingController(
      text: app.username.isNotEmpty ? app.username : 'astrbot',
    );
    _restorePassword();
  }

  Future<void> _restorePassword() async {
    final app = context.read<AppState>();
    final remember = await app.storage.readRememberPassword();
    final password = await app.storage.readPassword();
    if (!mounted) return;
    setState(() {
      _remember = remember;
      if (remember && password != null && password.isNotEmpty) {
        _password.text = password;
      }
    });
  }

  @override
  void dispose() {
    _server.dispose();
    _backup.dispose();
    _username.dispose();
    _password.dispose();
    _totp.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    final app = context.read<AppState>();
    final ok = await app.login(
      serverUrl: _server.text,
      backupUrl: _backup.text,
      username: _username.text,
      password: _password.text,
      totpCode: _showTotp ? _totp.text : null,
      rememberPassword: _remember,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!ok && app.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(app.error!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final busy = _submitting || app.status == ConnectionStatus.checking;

    return Scaffold(
      body: BrandBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: LogoBadge(size: 92)),
                    const SizedBox(height: 18),
                    Text(
                      'AstrBot 控制台',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Dot(color: kBrandCyan),
                        const SizedBox(width: 7),
                        Text(
                          '连接你的 AstrBot 服务',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(width: 7),
                        _Dot(color: kBrandPurple),
                      ],
                    ),
                    const SizedBox(height: 26),
                    GlassCard(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _server,
                              keyboardType: TextInputType.url,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: '主链接',
                                hintText: 'http://192.168.1.8:6185',
                                prefixIcon: Icon(Icons.dns_outlined),
                                helperText: '一般填内网 IP，优先使用',
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return '请输入主链接地址';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _backup,
                              keyboardType: TextInputType.url,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: '备用链接（可选）',
                                hintText: 'https://astrbot.ai77.top',
                                prefixIcon: Icon(Icons.cloud_outlined),
                                helperText: '主链接超时时自动切换，仅支持 IPv4',
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return null;
                                }
                                if (AstrBotApi.isIPv6Literal(value)) {
                                  return '备用链接仅支持 IPv4';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _username,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: '用户名',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) => value == null ||
                                      value.trim().isEmpty
                                  ? '请输入用户名'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _password,
                              obscureText: !_showPassword,
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: '密码',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _showPassword ? '隐藏密码' : '显示密码',
                                  icon: Icon(_showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined),
                                  onPressed: () => setState(
                                      () => _showPassword = !_showPassword),
                                ),
                              ),
                              validator: (value) =>
                                  value == null || value.isEmpty ? '请输入密码' : null,
                            ),
                            if (_showTotp) ...[
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _totp,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'TOTP 验证码',
                                  prefixIcon: Icon(Icons.shield_outlined),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                SizedBox(
                                  height: 40,
                                  width: 40,
                                  child: Checkbox(
                                    value: _remember,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    onChanged: (value) => setState(
                                        () => _remember = value ?? true),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Text('记住密码',
                                    style: TextStyle(fontSize: 13.5)),
                                const Spacer(),
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _showTotp = !_showTotp),
                                  child: Text(
                                    _showTotp ? '收起两步验证' : '两步验证',
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            GradientButton(
                              label: '连接',
                              busy: busy,
                              onPressed: busy ? null : _submit,
                            ),
                            if (app.error != null &&
                                app.status != ConnectionStatus.checking) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: scheme.error.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.error_outline,
                                        size: 18, color: scheme.error),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        app.error!,
                                        style: TextStyle(
                                            color: scheme.error, fontSize: 13),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '地址、账号密码即 WebUI 的登录凭据\n支持局域网直连与 Cloudflare 隧道域名',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                scheme.onSurfaceVariant.withValues(alpha: 0.75),
                            height: 1.6,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
