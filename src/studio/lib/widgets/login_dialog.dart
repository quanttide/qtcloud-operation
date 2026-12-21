import 'package:flutter/material.dart';

import '../services/auth_api.dart';

/// 登录结果：访问令牌与校验通过后的当前账号。
class LoginResult {
  /// 构造登录结果。
  const LoginResult({required this.token, required this.user});

  /// 访问令牌。
  final String token;

  /// 当前账号。
  final UserInfo user;
}

/// 登录对话框：粘贴 qtcloud-auth 访问令牌并向身份云校验。
class LoginDialog extends StatefulWidget {
  /// 构造登录对话框。
  const LoginDialog({super.key, required this.authApi, this.initialToken});

  /// 身份云客户端。
  final AuthApi authApi;

  /// 已有令牌（用于重新登录时预填）。
  final String? initialToken;

  @override
  State<LoginDialog> createState() => _LoginDialogState();
}

class _LoginDialogState extends State<LoginDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialToken ?? '',
  );
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = _controller.text.trim();
    if (token.isEmpty) {
      setState(() => _error = '请填写访问令牌');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final user = await widget.authApi.fetchUserInfo(token);
      if (!mounted) return;
      Navigator.of(context).pop(LoginResult(token: token, user: user));
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('登录'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '粘贴 qtcloud-auth 访问令牌（qtcloud-auth login 后保存在 ~/.config/quanttide/credentials.json）。读公开免登录，写入需要登录。',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: '访问令牌',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? '校验中…' : '登录'),
        ),
      ],
    );
  }
}
