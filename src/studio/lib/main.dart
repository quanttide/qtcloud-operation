// 运营工作台：内容、活动、用户三条导航栏，每条一组卡片。
import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart' as operation;

void main() => runApp(const OperationStudioApp());

class OperationStudioApp extends StatelessWidget {
  const OperationStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '量潮产品运营工作台',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0969DA),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _sections = ['内容', '活动', '用户'];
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
            destinations: [
              for (final s in _sections)
                NavigationRailDestination(
                  icon: const Icon(Icons.circle_outlined),
                  selectedIcon: const Icon(Icons.circle),
                  label: Text(s),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_sections[_index],
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  const Text('卡片待接入：每个内容、每个活动、每类／每层用户各一张。'),
                  Text('标准库 v${operation.version}',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
