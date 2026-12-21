import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
}
