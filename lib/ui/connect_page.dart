import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key});

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _server;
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
      text: app.serverUrl.isNotEmpty ? app.serverUrl : 'http://192.168.1.8:6185',
    );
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
    _username.dispose();
    _password.dispose();
    _totp.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final app = context.read<AppState>();
    final ok = await app.login(
      serverUrl: _server.text,
      username: _username.text,
      password: _password.text,
      totpCode: _showTotp ? _totp.text : null,
      rememberPassword: _remember,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!ok && app.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(app.error!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final busy = _submitting || app.status == ConnectionStatus.checking;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.hub_rounded, size: 56, color: scheme.primary),
                    const SizedBox(height: 12),
                    Text(
                      'AstrBot 控制台',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '连接局域网内的 AstrBot 服务',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _server,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: '服务器地址',
                        hintText: 'http://192.168.1.8:6185',
                        prefixIcon: Icon(Icons.dns_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return '请输入服务器地址';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _username,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: '用户名',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty ? '请输入用户名' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      obscureText: !_showPassword,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: '密码',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _showPassword ? '隐藏密码' : '显示密码',
                          icon: Icon(_showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                      ),
                      validator: (value) =>
                          value == null || value.isEmpty ? '请输入密码' : null,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Checkbox(
                          value: _remember,
                          onChanged: (value) =>
                              setState(() => _remember = value ?? true),
                        ),
                        const Text('记住密码'),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setState(() => _showTotp = !_showTotp),
                          child: Text(_showTotp ? '收起两步验证' : '两步验证码'),
                        ),
                      ],
                    ),
                    if (_showTotp)
                      TextFormField(
                        controller: _totp,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'TOTP 验证码（若已开启）',
                          prefixIcon: Icon(Icons.shield_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                      child: busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.4),
                            )
                          : const Text('连接'),
                    ),
                    if (app.error != null && app.status != ConnectionStatus.checking) ...[
                      const SizedBox(height: 12),
                      Text(
                        app.error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.error),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      '地址、账号密码即 WebUI 的登录凭据；可在服务端设置中修改。',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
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
