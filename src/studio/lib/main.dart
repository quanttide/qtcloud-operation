// 运营工作台：反馈、故事两条导航栏，每条一组卡片。
import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart' as operation;

import 'screens/feedback_page.dart';
import 'screens/story_page.dart';
import 'services/operation_api.dart';

void main() => runApp(const OperationStudioApp());

class OperationStudioApp extends StatelessWidget {
  const OperationStudioApp({super.key, this.api});

  /// 注入的 provider 客户端，缺省连生产网关。
  final OperationApi? api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '量潮产品运营工作台',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0969DA),
        useMaterial3: true,
      ),
      home: HomePage(api: api),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.api});

  /// 注入的 provider 客户端，缺省连生产网关。
  final OperationApi? api;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final OperationApi _api = widget.api ?? OperationApi();
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
            child: _index == 0 ? FeedbackPage(api: _api) : StoryPage(api: _api),
          ),
        ],
      ),
    );
  }
}
