// 运营工作台：反馈、故事、地图三条导航栏，每条一组卡片；写入需登录。
import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart' as operation;

import 'screens/feedback_page.dart';
import 'screens/map_page.dart';
import 'screens/rule_page.dart';
import 'screens/story_page.dart';
import 'services/auth_api.dart';
import 'services/operation_api.dart';
import 'services/token_store.dart';
import 'theme.dart';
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
      theme: buildStudioTheme(),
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
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              user: _user,
              onLogin: _login,
              onLogout: _logout,
              onOpenRules: _openRules,
            ),
            Expanded(
              child: Row(
                children: [
                  _Sidebar(
                    index: _index,
                    onSelect: (i) => setState(() => _index = i),
                    version: operation.version,
                  ),
                  Expanded(
                    child: switch (_index) {
                      0 => FeedbackPage(api: _api, token: _token),
                      1 => StoryPage(api: _api, token: _token),
                      _ => MapPage(api: _api, token: _token),
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.user,
    required this.onLogin,
    required this.onLogout,
    required this.onOpenRules,
  });

  final UserInfo? user;
  final VoidCallback onLogin;
  final VoidCallback onLogout;
  final VoidCallback onOpenRules;

  static const _actionStyle = ButtonStyle(
    foregroundColor: WidgetStatePropertyAll(Color(0xFF566176)),
    textStyle: WidgetStatePropertyAll(
      TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
    ),
    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
  );

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 720;
    return Container(
      height: compact ? 56 : 64,
      decoration: const BoxDecoration(
        color: StudioColors.surface,
        border: Border(bottom: BorderSide(color: StudioColors.line)),
      ),
      padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 28),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3478EF), Color(0xFF1748AD)],
              ),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Text(
              '潮',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              '量潮产品运营工作台',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 14 : 17,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: StudioColors.ink,
              ),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onOpenRules,
            style: _actionStyle,
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: const Text('质检规则'),
          ),
          if (user != null) ...[
            if (!compact)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '已登录：${user!.displayName}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: StudioColors.muted,
                  ),
                ),
              ),
            TextButton(
              onPressed: onLogout,
              style: _actionStyle,
              child: const Text('退出'),
            ),
          ] else
            TextButton.icon(
              onPressed: onLogin,
              style: _actionStyle,
              icon: const Icon(Icons.person_outline, size: 18),
              label: const Text('登录'),
            ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.index,
    required this.onSelect,
    required this.version,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final String version;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 720;
    return Container(
      width: compact ? 62 : 88,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 10,
        vertical: compact ? 14 : 20,
      ),
      decoration: const BoxDecoration(
        color: StudioColors.surface,
        border: Border(right: BorderSide(color: StudioColors.line)),
      ),
      child: Column(
        children: [
          _SidebarItem(
            icon: Icons.chat_bubble_outline,
            activeIcon: Icons.chat_bubble,
            label: '反馈',
            active: index == 0,
            onTap: () => onSelect(0),
          ),
          const SizedBox(height: 8),
          _SidebarItem(
            icon: Icons.menu_book_outlined,
            activeIcon: Icons.menu_book,
            label: '故事',
            active: index == 1,
            onTap: () => onSelect(1),
          ),
          const SizedBox(height: 8),
          _SidebarItem(
            icon: Icons.map_outlined,
            activeIcon: Icons.map,
            label: '地图',
            active: index == 2,
            onTap: () => onSelect(2),
          ),
          const SizedBox(height: 28),
          Text(
            '版本\nv$version',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              height: 1.7,
              color: Color(0xFF98A1B1),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = active ? StudioColors.blue : const Color(0xFF667186);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: StudioColors.blueSoft.withValues(alpha: 0.5),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 66,
          decoration: BoxDecoration(
            color: active ? StudioColors.blueSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? activeIcon : icon, size: 20, color: fg),
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: fg,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
