import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/screens/feedback_page.dart';

import 'fake_provider.dart';

void main() {
  testWidgets('新建、编辑、删除反馈', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FeedbackPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 新建
    await tester.tap(find.widgetWithText(FilledButton, '新建反馈'));
    await tester.pumpAndSettle();
    final formFields = find.byType(TextFormField);
    await tester.enterText(formFields.at(0), '新的原话');
    await tester.enterText(formFields.at(1), 'qtcloud');
    await tester.enterText(formFields.at(2), 'operation');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(backend.feedbacks, hasLength(2));
    expect(find.text('新的原话'), findsOneWidget);

    // 编辑
    await tester.tap(find.text('新的原话'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '改后的原话');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(backend.feedbacks.last['content'], '改后的原话');
    expect(find.text('改后的原话'), findsOneWidget);

    // 删除
    await tester.tap(find.text('改后的原话'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();

    expect(backend.feedbacks, hasLength(1));
    expect(find.text('改后的原话'), findsNothing);
  });

  testWidgets('按业务与产品过滤反馈', (tester) async {
    final backend = FakeBackend(
      feedbacks: [
        feedbackJson,
        {
          ...feedbackJson,
          'id': 'f-002',
          'content': '另一条课程反馈',
          'business': 'qtcourse',
          'product': 'course',
        },
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FeedbackPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('在没有这个平台之前'), findsOneWidget);
    expect(find.textContaining('另一条课程反馈'), findsOneWidget);

    await tester.tap(find.text('业务：全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('qtcourse').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('在没有这个平台之前'), findsNothing);
    expect(find.textContaining('另一条课程反馈'), findsOneWidget);
    expect(find.text('显示 1 条反馈'), findsOneWidget);

    await tester.tap(find.text('产品：全部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('course').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('另一条课程反馈'), findsOneWidget);
  });

  testWidgets('未登录时写入提示先登录', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FeedbackPage(api: backend.api())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, '新建反馈'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '未登录写入');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.textContaining('写入需要登录'), findsOneWidget);
    expect(backend.feedbacks, hasLength(1));
  });

  testWidgets('写入被质检拦截时列出违规规则与理由', (tester) async {
    final backend = FakeBackend(
      qualityViolations: const [
        {'rule': 'feedback.judgement', 'reason': '不是判断'},
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FeedbackPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, '新建反馈'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '做件事');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.text('未通过质检'), findsOneWidget);
    expect(find.textContaining('feedback.judgement：不是判断'), findsOneWidget);
    expect(backend.feedbacks, hasLength(1));
  });
}
