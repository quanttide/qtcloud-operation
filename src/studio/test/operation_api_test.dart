import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quanttide_operation/quanttide_operation.dart';
import 'package:qtcloud_operation_studio/services/operation_api.dart';

import 'fake_provider.dart';

void main() {
  test('读取三类资源走网关前缀并解析', () async {
    final seen = <String>[];
    final api = OperationApi(
      baseUrl: '$testBaseUrl/',
      client: MockClient((request) async {
        seen.add(request.url.path);
        final String payload = switch (request.url.path) {
          '/qtcloud-operation/feedbacks' => jsonEncode([feedbackJson]),
          '/qtcloud-operation/stories' => jsonEncode([storyJson]),
          '/qtcloud-operation/relations' => jsonEncode([relationJson]),
          _ => '[]',
        };
        return http.Response(
          payload,
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    expect((await api.fetchFeedbacks()).single.business, 'qtcloud');
    expect((await api.fetchStories()).single.label, '新课衔接诊断');
    expect((await api.fetchRelations()).single.feedbackId, 'f-001');
    expect(seen, [
      '/qtcloud-operation/feedbacks',
      '/qtcloud-operation/stories',
      '/qtcloud-operation/relations',
    ]);
  });

  test('非 2xx 抛出带错误码的异常', () async {
    final api = OperationApi(
      baseUrl: testBaseUrl,
      client: MockClient(
        (request) async => http.Response(
          '{"error":"not_found"}',
          404,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    await expectLater(
      api.fetchFeedbacks(),
      throwsA(
        isA<OperationApiException>()
            .having((e) => e.statusCode, 'statusCode', 404)
            .having((e) => e.code, 'code', 'not_found'),
      ),
    );
  });

  test('反馈写操作：新建、局部更新、删除', () async {
    final backend = FakeBackend();
    final api = backend.api();

    final created = await api.createFeedback(
      content: '新原话',
      business: 'qtcloud',
      product: 'operation',
      token: testToken,
    );
    expect(created.content, '新原话');
    expect(created.business, 'qtcloud');
    expect(created.feedback.createdBy, 'u-1');

    final updated = await api.updateFeedback(
      created.id,
      content: '改后原话',
      business: '',
      product: '',
      token: testToken,
    );
    expect(updated.content, '改后原话');
    expect(updated.business, isNull);
    expect(updated.product, isNull);

    await api.deleteFeedback(updated.id, token: testToken);
    expect(backend.feedbacks.any((row) => row['id'] == updated.id), isFalse);
    expect(
      backend.requests
          .where((r) => r.method != 'GET')
          .every(
            (r) => r.headers.entries.any(
              (e) =>
                  e.key.toLowerCase() == 'authorization' &&
                  e.value == 'Bearer $testToken',
            ),
          ),
      isTrue,
    );
  });

  test('故事与关联写操作：新建、更新、建关联、断开、删除', () async {
    final backend = FakeBackend();
    final api = backend.api();

    final story = await api.createStory(
      name: 'second-story',
      label: '第二故事',
      story: const StoryBody(who: '运营', what: '看数据', why: '少猜'),
      criteria: const [Criterion(given: '已有数据', then: '看得出趋势')],
      business: 'qtcloud',
      product: 'operation',
      token: testToken,
    );
    expect(story.name, 'second-story');
    expect(story.business, 'qtcloud');

    final updatedStory = await api.updateStory(
      story.id,
      name: 'second-story',
      label: '改名故事',
      story: const StoryBody(who: '运营', what: '看数据', why: '少猜'),
      criteria: const [Criterion(given: '已有数据', when: '提出问题时', then: '看得出趋势')],
      business: '',
      product: '',
      token: testToken,
    );
    expect(updatedStory.label, '改名故事');
    expect(updatedStory.business, isNull);
    expect(updatedStory.criteria.single.when, '提出问题时');

    final relation = await api.createRelation(
      feedbackId: 'f-001',
      storyId: story.id,
      token: testToken,
    );
    expect(relation.storyId, story.id);
    expect(backend.relations, hasLength(2));

    await expectLater(
      api.createRelation(
        feedbackId: 'f-001',
        storyId: 's-001',
        token: testToken,
      ),
      throwsA(
        isA<OperationApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'duplicate_relation'),
      ),
    );

    await api.deleteRelation(relation.id, token: testToken);
    expect(backend.relations.any((row) => row['id'] == relation.id), isFalse);

    await api.deleteStory(story.id, token: testToken);
    expect(backend.stories.any((row) => row['id'] == story.id), isFalse);
  });

  test('写操作缺令牌返回 authorization_required', () async {
    final backend = FakeBackend();
    final api = backend.api();

    await expectLater(
      api.createFeedback(content: '未登录写入'),
      throwsA(
        isA<OperationApiException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.code, 'code', 'authorization_required'),
      ),
    );
    expect(backend.feedbacks, hasLength(1));
  });
}
