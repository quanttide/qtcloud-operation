import 'package:flutter_test/flutter_test.dart';
import 'package:quanttide_operation/quanttide_operation.dart';
import 'package:qtcloud_operation_studio/models/platform_feedback.dart';
import 'package:qtcloud_operation_studio/models/platform_story.dart';
import 'package:qtcloud_operation_studio/models/quality_rule.dart';

import 'fake_provider.dart';

void main() {
  test('平台反馈包装保留审计键与平台层标记', () {
    final item = PlatformFeedback.fromJson(feedbackJson);
    expect(item.id, 'f-001');
    expect(item.content, contains('改动课程比较慢'));
    expect(item.feedback.createdBy, 'u-1');
    expect(item.feedback.createdAt, '2026-12-20T17:12:00+08:00');
    expect(item.business, 'qtcloud');
    expect(item.product, 'operation');
  });

  test('平台层标记缺省为空', () {
    final json = Map<String, dynamic>.of(feedbackJson)
      ..remove('business')
      ..remove('product');
    final item = PlatformFeedback.fromJson(json);
    expect(item.business, isNull);
    expect(item.product, isNull);
  });

  test('平台故事解析三段与验收', () {
    final item = PlatformStory.fromJson(storyJson);
    expect(item.label, '新课衔接诊断');
    expect(item.body.who, '课程负责人');
    expect(item.body.what, contains('衔接断层'));
    expect(item.criteria, hasLength(1));
    expect(item.criteria.single.when, isNull);
    expect(item.story.createdBy, 'u-1');
    expect(item.business, 'qtcloud');
  });

  test('关联模型解析两端引用', () {
    final relation = FeedbackToStory.fromJson(relationJson);
    expect(relation.feedbackId, 'f-001');
    expect(relation.storyId, 's-001');
    expect(relation.createdBy, 'u-1');
  });

  test('质检规则解析字段与中文标签', () {
    final item = QualityRule.fromJson(ruleJson);
    expect(item.id, 'rule-001');
    expect(item.target, 'feedback');
    expect(item.key, 'feedback.judgement');
    expect(item.severity, 'hard');
    expect(item.createdBy, 'u-1');
    expect(item.createdAt, '2026-12-20T16:00:00+08:00');
    expect(QualityRule.targetLabel('feedback'), '反馈');
    expect(QualityRule.targetLabel('relation'), '关联');
    expect(QualityRule.severityLabel('soft'), '软性');
    final violation = QualityViolation.fromJson({
      'rule': 'feedback.judgement',
      'reason': '不是判断',
    });
    expect(violation.rule, 'feedback.judgement');
    expect(violation.reason, '不是判断');
  });
}
