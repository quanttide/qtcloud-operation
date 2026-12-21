import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/main.dart';

import 'fake_provider.dart';

void main() {
  testWidgets('两条导航栏在位并展示反馈与故事', (tester) async {
    await tester.pumpWidget(OperationStudioApp(api: fakeApi()));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('反馈'), findsWidgets);
    expect(find.text('故事'), findsOneWidget);
    expect(find.textContaining('在没有这个平台之前'), findsOneWidget);

    await tester.tap(find.text('故事'));
    await tester.pumpAndSettle();
    expect(find.text('新课衔接诊断'), findsOneWidget);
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
}
