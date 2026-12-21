import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtcloud_operation_studio/services/operation_api.dart';

/// 测试用反馈 JSON，形状对齐 provider `GET /feedbacks`。
const Map<String, dynamic> feedbackJson = {
  'id': 'f-001',
  'content': '在没有这个平台之前，我改动课程比较慢。\n\n第二句原话。',
  'created_by': 'u-1',
  'updated_by': 'u-1',
  'created_at': '2026-12-20T17:12:00+08:00',
  'updated_at': '2026-12-20T18:45:00+08:00',
  'business': 'qtcloud',
  'product': 'operation',
};

/// 测试用用户故事 JSON，形状对齐 provider `GET /stories`。
const Map<String, dynamic> storyJson = {
  'id': 's-001',
  'name': 'new-course-diagnosis',
  'label': '新课衔接诊断',
  'story': {
    'who': '课程负责人',
    'what': '在衔接关系未定时诊断新课的衔接断层',
    'why': '不必先想清衔接蓝图',
  },
  'criteria': [
    {'given': '课程云里已有两门课', 'then': '报出至少一处衔接断层'},
  ],
  'created_by': 'u-1',
  'updated_by': 'u-1',
  'created_at': '2026-12-20T17:05:00+08:00',
  'updated_at': '2026-12-20T18:40:00+08:00',
  'business': 'qtcloud',
  'product': 'operation',
};

/// 测试用关联 JSON，形状对齐 provider `GET /relations`。
const Map<String, dynamic> relationJson = {
  'id': 'r-001',
  'feedback_id': 'f-001',
  'story_id': 's-001',
  'created_by': 'u-1',
  'updated_by': 'u-1',
  'created_at': '2026-12-20T18:50:00+08:00',
  'updated_at': '2026-12-20T18:50:00+08:00',
};

/// 测试用网关基址（含网关前缀）。
const String testBaseUrl = 'http://provider.test/qtcloud-operation';

/// 构造走假 provider 的客户端；三类资源按路径返回默认夹具。
OperationApi fakeApi({
  List<Map<String, dynamic>> feedbacks = const [feedbackJson],
  List<Map<String, dynamic>> stories = const [storyJson],
  List<Map<String, dynamic>> relations = const [relationJson],
}) {
  return OperationApi(
    baseUrl: testBaseUrl,
    client: MockClient((request) async {
      final Object? payload = switch (request.url.path) {
        '/qtcloud-operation/feedbacks' => feedbacks,
        '/qtcloud-operation/stories' => stories,
        '/qtcloud-operation/relations' => relations,
        _ => null,
      };
      if (payload == null) {
        return http.Response(
          '{"error":"not_found"}',
          404,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(
        jsonEncode(payload),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}
