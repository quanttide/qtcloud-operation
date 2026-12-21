import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/screens/rule_page.dart';

import 'fake_provider.dart';

void main() {
  testWidgets('列出规则并按对象层过滤', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: RulePage(api: backend.api(), token: testToken),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('只收判断'), findsOneWidget);
    expect(find.text('三段成立'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, '故事'));
    await tester.pumpAndSettle();

    expect(backend.requests.last.url.queryParameters['target'], 'story');
    expect(find.text('只收判断'), findsNothing);
    expect(find.text('三段成立'), findsOneWidget);
  });

  testWidgets('新建、编辑、删除质检规则', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: RulePage(api: backend.api(), token: testToken),
      ),
    );
    await tester.pumpAndSettle();

    // 新建
    await tester.tap(find.widgetWithText(FilledButton, '新建规则'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'relation.support');
    await tester.enterText(fields.at(1), '反馈支撑故事');
    await tester.enterText(fields.at(2), '这条反馈支撑这条故事吗？');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(backend.rules, hasLength(3));
    expect(backend.rules.last['key'], 'relation.support');
    expect(backend.rules.last['severity'], 'hard');
    expect(find.text('反馈支撑故事'), findsOneWidget);

    // 编辑
    await tester.ensureVisible(find.text('反馈支撑故事'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('反馈支撑故事'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '改名规则');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(backend.rules.last['title'], '改名规则');
    expect(find.text('改名规则'), findsOneWidget);

    // 删除
    await tester.ensureVisible(find.text('改名规则'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('改名规则'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();

    expect(backend.rules, hasLength(2));
    expect(find.text('改名规则'), findsNothing);
  });

  testWidgets('未登录时改规则提示先登录', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(MaterialApp(home: RulePage(api: backend.api())));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, '新建规则'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'feedback.extra');
    await tester.enterText(fields.at(1), '额外规则');
    await tester.enterText(fields.at(2), '这条成立吗？');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.textContaining('写入需要登录'), findsOneWidget);
    expect(backend.rules, hasLength(2));
  });
}
