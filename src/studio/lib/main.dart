// 运营工作台：反馈、故事两条导航栏，每条一组卡片；写入需登录。
import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart' as operation;

import 'screens/feedback_page.dart';
import 'screens/rule_page.dart';
import 'screens/story_page.dart';
import 'services/auth_api.dart';
import 'services/operation_api.dart';
import 'services/token_store.dart';
import 'widgets/login_dialog.dart';

void main() => runApp(const OperationStudioApp());

class OperationStudioApp extends StatelessWidget {
  const OperationStudioApp({super.key, this.api, this.authApi});

  /// 注入的 provider 客户端，缺省连生产网关。
  final OperationApi? api;

  /// 注入的身份云客户端，缺省连生产网关。
  final AuthApi? authApi;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '量潮产品运营工作台',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0969DA),
        useMaterial3: true,
      ),
      home: HomePage(api: api, authApi: authApi),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.api, this.authApi});

  /// 注入的 provider 客户端，缺省连生产网关。
  final OperationApi? api;

  /// 注入的身份云客户端，缺省连生产网关。
  final AuthApi? authApi;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final OperationApi _api = widget.api ?? OperationApi();
  late final AuthApi _authApi = widget.authApi ?? AuthApi();
  String? _token;
  UserInfo? _user;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final stored = TokenStore.read();
    if (stored != null) {
      _token = stored;
      _verifyStoredToken(stored);
    }
  }

  Future<void> _verifyStoredToken(String token) async {
    try {
      final user = await _authApi.fetchUserInfo(token);
      if (!mounted) return;
      setState(() => _user = user);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _token = null;
        _user = null;
      });
      TokenStore.clear();
    }
  }

  Future<void> _login() async {
    final result = await showDialog<LoginResult>(
      context: context,
      builder: (context) =>
          LoginDialog(authApi: _authApi, initialToken: _token),
    );
    if (result == null || !mounted) return;
    setState(() {
      _token = result.token;
      _user = result.user;
    });
    TokenStore.write(result.token);
  }

  void _logout() {
    setState(() {
      _token = null;
      _user = null;
    });
    TokenStore.clear();
  }

  void _openRules() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RulePage(api: _api, token: _token),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('量潮产品运营工作台'),
        actions: [
          TextButton.icon(
            onPressed: _openRules,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('质检规则'),
          ),
          if (_user != null) ...[
            Center(child: Text('已登录：${_user!.displayName}')),
            TextButton(onPressed: _logout, child: const Text('退出')),
          ] else
            TextButton.icon(
              onPressed: _login,
              icon: const Icon(Icons.person_outline),
              label: const Text('登录'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _index,
            labelType: NavigationRailLabelType.all,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.chat_bubble_outline),
                selectedIcon: Icon(Icons.chat_bubble),
                label: Text('反馈'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book),
                label: Text('故事'),
              ),
            ],
            trailing: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Tooltip(
                message: '产品运营标准库版本',
                child: Text(
                  'v${operation.version}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: _index == 0
                ? FeedbackPage(api: _api, token: _token)
                : StoryPage(api: _api, token: _token),
          ),
        ],
      ),
    );
  }
}
