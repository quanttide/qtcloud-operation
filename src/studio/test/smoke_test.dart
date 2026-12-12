import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qtcloud_operation_studio/main.dart';

void main() {
  testWidgets('三条导航栏在位', (tester) async {
    await tester.pumpWidget(const OperationStudioApp());
    expect(find.byType(NavigationRail), findsOneWidget);
    for (final section in ['内容', '活动', '用户']) {
      expect(find.text(section), findsWidgets);
    }
  });
}
