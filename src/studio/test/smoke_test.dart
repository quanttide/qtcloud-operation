import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/main.dart';

import 'fake_provider.dart';

void main() {
  testWidgets('三条导航栏在位并展示反馈、故事与地图', (tester) async {
    await tester.pumpWidget(OperationStudioApp(api: fakeApi()));
    await tester.pumpAndSettle();

    expect(find.text('反馈'), findsWidgets);
    expect(find.text('故事'), findsOneWidget);
    expect(find.text('地图'), findsOneWidget);
    expect(find.textContaining('在没有这个平台之前'), findsOneWidget);

    await tester.tap(find.text('故事'));
    await tester.pumpAndSettle();
    expect(find.text('新课衔接诊断'), findsOneWidget);

    await tester.tap(find.text('地图'));
    await tester.pumpAndSettle();
    expect(find.text('qtcloud · operation'), findsOneWidget);
    expect(find.text('共 1 张地图'), findsOneWidget);
  });

  testWidgets('故事详情列出来源反馈', (tester) async {
    await tester.pumpWidget(OperationStudioApp(api: fakeApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('故事'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新课衔接诊断'));
    await tester.pumpAndSettle();

    expect(find.text('来源反馈'), findsOneWidget);
    expect(find.textContaining('课程负责人'), findsOneWidget);
    expect(find.textContaining('在没有这个平台之前'), findsOneWidget);
  });

  testWidgets('粘贴令牌登录后显示当前账号', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      OperationStudioApp(api: backend.api(), authApi: fakeAuthApi()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      testToken,
    );
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.textContaining('已登录：测试员'), findsOneWidget);
    expect(find.text('退出'), findsOneWidget);
  });

  testWidgets('右上角进入质检规则', (tester) async {
    await tester.pumpWidget(OperationStudioApp(api: fakeApi()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('质检规则'));
    await tester.pumpAndSettle();

    expect(find.text('只收判断'), findsOneWidget);
    expect(find.text('三段成立'), findsOneWidget);
  });
}
