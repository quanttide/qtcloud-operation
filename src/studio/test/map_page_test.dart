import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/screens/map_page.dart';

import 'fake_provider.dart';

void main() {
  testWidgets('展示地图并打开二维视图', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('qtcloud · operation'), findsOneWidget);
    expect(find.text('共 1 张地图'), findsOneWidget);

    await tester.tap(find.text('qtcloud · operation'));
    await tester.pumpAndSettle();

    expect(find.text('收录反馈'), findsOneWidget);
    expect(find.text('整理故事'), findsOneWidget);
    expect(find.text('↳ 配对反馈'), findsOneWidget);
    expect(find.text('新课衔接诊断'), findsOneWidget);
  });

  testWidgets('新建、编辑、删除地图', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 新建：一个旅程位置加一个落点。
    await tester.tap(find.widgetWithText(FilledButton, '新建地图'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '目标位置');
    await tester.ensureVisible(find.text('添加落点'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加落点'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(DropdownButton<String?>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String?>).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新课衔接诊断').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(DropdownButton<String?>).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String?>).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('目标位置').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextFormField).at(1));
    await tester.enterText(find.byType(TextFormField).at(1), 'qtcloud');
    await tester.ensureVisible(find.byType(TextFormField).at(2));
    await tester.enterText(find.byType(TextFormField).at(2), 'course');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(backend.maps, hasLength(2));
    final created = backend.maps.last;
    expect(created['journeys'], hasLength(1));
    expect(created['placements'], hasLength(1));
    expect(created['business'], 'qtcloud');
    expect(created['product'], 'course');
    expect(find.text('qtcloud · course'), findsOneWidget);

    // 编辑位置名。
    await tester.tap(find.text('qtcloud · course'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '改后位置');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    final edited = backend.maps.last;
    expect((edited['journeys'] as List).first['label'], '改后位置');

    // 删除这张地图。
    await tester.tap(find.text('qtcloud · course'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '删除'));
    await tester.pumpAndSettle();

    expect(backend.maps, hasLength(1));
  });
  testWidgets('同一业务与产品不能建第二张地图', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, '新建地图'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '重复范围');
    await tester.ensureVisible(find.byType(TextFormField).at(1));
    await tester.enterText(find.byType(TextFormField).at(1), 'qtcloud');
    await tester.ensureVisible(find.byType(TextFormField).at(2));
    await tester.enterText(find.byType(TextFormField).at(2), 'operation');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.textContaining('已经有地图'), findsOneWidget);
    expect(backend.maps, hasLength(1));
  });

  testWidgets('地图必须填业务与产品', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapPage(api: backend.api(), token: testToken),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, '新建地图'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '范围必填');
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.text('业务标记不能为空'), findsOneWidget);
    expect(find.text('产品标记不能为空'), findsOneWidget);
    expect(backend.maps, hasLength(1));
  });
}
