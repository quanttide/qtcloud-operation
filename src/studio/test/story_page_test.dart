import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/screens/story_page.dart';

import 'fake_provider.dart';

void main() {
  testWidgets('新建故事并维护关联', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoryPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 新建故事
    await tester.tap(find.widgetWithText(FilledButton, '新建故事'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'new-story');
    await tester.enterText(fields.at(1), '新故事');
    await tester.enterText(fields.at(2), '课程负责人');
    await tester.enterText(fields.at(3), '诊断衔接断层');
    await tester.enterText(fields.at(4), '少走弯路');
    await tester.enterText(fields.at(5), '已有两门课');
    await tester.enterText(fields.at(7), '报出断层');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(backend.stories, hasLength(2));
    expect(find.text('新故事'), findsOneWidget);

    // 打开详情并添加关联
    await tester.tap(find.text('新故事'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加关联'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('在没有这个平台之前'));
    await tester.pumpAndSettle();

    expect(backend.relations, hasLength(2));
    expect(
      backend.relations.any(
        (row) => row['story_id'] == backend.stories.last['id'],
      ),
      isTrue,
    );
  });

  testWidgets('按业务与产品过滤故事', (tester) async {
    final backend = FakeBackend(
      stories: [
        storyJson,
        {
          ...storyJson,
          'id': 's-002',
          'name': 'another-story',
          'label': '另一故事',
          'business': 'qtcourse',
          'product': 'course',
        },
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoryPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('新课衔接诊断'), findsOneWidget);
    expect(find.text('另一故事'), findsOneWidget);

    await tester.tap(find.text('业务：全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('qtcourse').last);
    await tester.pumpAndSettle();

    expect(find.text('新课衔接诊断'), findsNothing);
    expect(find.text('另一故事'), findsOneWidget);
    expect(find.text('显示 1 条故事'), findsOneWidget);

    await tester.tap(find.text('产品：全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('course').last);
    await tester.pumpAndSettle();

    expect(find.text('另一故事'), findsOneWidget);
  });

  testWidgets('编辑与删除故事，并能断开关联', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoryPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 断开原故事与反馈的关联
    await tester.tap(find.text('新课衔接诊断'));
    await tester.pumpAndSettle();
    expect(find.textContaining('反馈 f-001'), findsOneWidget);
    await tester.ensureVisible(find.text('断开'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('断开'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '断开'));
    await tester.pumpAndSettle();

    expect(backend.relations, isEmpty);
    expect(find.textContaining('反馈 f-001'), findsNothing);

    // 编辑故事
    await tester.tap(find.text('新课衔接诊断'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '改名故事');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(backend.stories.single['label'], '改名故事');
    expect(find.text('改名故事'), findsOneWidget);

    // 删除故事
    await tester.tap(find.text('改名故事'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();

    expect(backend.stories, isEmpty);
    expect(find.text('改名故事'), findsNothing);
  });
}
