import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/models/platform_story.dart';
import 'package:qtcloud_operation_studio/models/platform_story_map.dart';
import 'package:qtcloud_operation_studio/screens/map_detail_page.dart';

import 'fake_provider.dart';

PlatformStoryMap _mapWith({
  List<Map<String, dynamic>>? journeys,
  List<Map<String, dynamic>>? placements,
}) {
  return PlatformStoryMap.fromJson({
    ...mapJson,
    'journeys': journeys ?? mapJson['journeys'],
    'placements': placements ?? mapJson['placements'],
  });
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required FakeBackend backend,
  required PlatformStoryMap map,
  List<PlatformStory> stories = const [],
  String? token = testToken,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MapDetailPage(
        api: backend.api(),
        token: token,
        map: map,
        stories: stories,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('空地图给出说明与编辑入口', (tester) async {
    final backend = FakeBackend();
    await _pumpDetail(
      tester,
      backend: backend,
      map: _mapWith(journeys: const [], placements: const []),
    );

    expect(find.text('地图还没有组织用户故事'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '编辑地图'), findsOneWidget);
  });

  testWidgets('故事引用失效时保留位置并可去编辑', (tester) async {
    final backend = FakeBackend();
    await _pumpDetail(
      tester,
      backend: backend,
      map: _mapWith(
        placements: const [
          {
            'story_id': 's-missing',
            'journey_id': 'b3c1d2e4-5f6a-4b7c-8d9e-0f1a2b3c4d5e',
          },
        ],
      ),
    );

    expect(find.text('（故事不存在）'), findsOneWidget);
    expect(find.byTooltip('故事不存在，编辑地图可移除这条引用'), findsOneWidget);
  });

  testWidgets('编辑时可以调整旅程顺序', (tester) async {
    final backend = FakeBackend();
    await _pumpDetail(
      tester,
      backend: backend,
      map: _mapWith(),
      stories: [PlatformStory.fromJson(storyJson)],
    );

    await tester.tap(find.byTooltip('地图操作'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('下移这个旅程位置').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    final journeys = backend.maps.last['journeys'] as List;
    expect(journeys.first['label'], '整理故事');
    expect(find.text('已更新地图'), findsOneWidget);
  });

  testWidgets('点击故事单元格回指故事详情', (tester) async {
    final backend = FakeBackend();
    await _pumpDetail(
      tester,
      backend: backend,
      map: _mapWith(),
      stories: [PlatformStory.fromJson(storyJson)],
    );

    await tester.tap(find.text('新课衔接诊断'));
    await tester.pumpAndSettle();

    expect(find.text('故事描述'), findsOneWidget);
    expect(find.text('课程负责人'), findsOneWidget);
    expect(find.text('关闭'), findsOneWidget);
  });
}
