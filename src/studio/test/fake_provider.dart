import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtcloud_operation_studio/services/auth_api.dart';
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
  'story': {'who': '课程负责人', 'what': '在衔接关系未定时诊断新课的衔接断层', 'why': '不必先想清衔接蓝图'},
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

/// 测试用用户故事地图 JSON，形状对齐 provider `GET /maps`。
const Map<String, dynamic> mapJson = {
  'id': '8a4c2e6f-1b3d-4a5c-9e7f-2d4b6c8e0a1f',
  'journeys': [
    {
      'id': 'b3c1d2e4-5f6a-4b7c-8d9e-0f1a2b3c4d5e',
      'label': '收录反馈',
      'parent': null,
    },
    {
      'id': 'c4d2e3f5-6a7b-4c8d-9e0f-1a2b3c4d5e6f',
      'label': '整理故事',
      'parent': null,
    },
    {
      'id': 'd5e3f4a6-7b8c-4d9e-8f0a-2b3c4d5e6f70',
      'label': '配对反馈',
      'parent': 'c4d2e3f5-6a7b-4c8d-9e0f-1a2b3c4d5e6f',
    },
  ],
  'placements': [
    {'story_id': 's-001', 'journey_id': 'b3c1d2e4-5f6a-4b7c-8d9e-0f1a2b3c4d5e'},
  ],
  'created_by': 'u-1',
  'updated_by': 'u-1',
  'created_at': '2026-12-21T10:00:00+08:00',
  'updated_at': '2026-12-21T10:00:00+08:00',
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

/// 测试用质检规则 JSON（反馈层），形状对齐 provider `GET /rules`。
const Map<String, dynamic> ruleJson = {
  'id': 'rule-001',
  'target': 'feedback',
  'key': 'feedback.judgement',
  'title': '只收判断',
  'question': '内容是判断吗？',
  'severity': 'hard',
  'created_by': 'u-1',
  'updated_by': 'u-1',
  'created_at': '2026-12-20T16:00:00+08:00',
  'updated_at': '2026-12-20T16:00:00+08:00',
};

/// 测试用质检规则 JSON（故事层）。
const Map<String, dynamic> storyRuleJson = {
  'id': 'rule-002',
  'target': 'story',
  'key': 'story.three-parts',
  'title': '三段成立',
  'question': '谁、要什么、为什么三段成立吗？',
  'severity': 'hard',
  'created_by': 'u-1',
  'updated_by': 'u-1',
  'created_at': '2026-12-20T16:00:00+08:00',
  'updated_at': '2026-12-20T16:00:00+08:00',
};

/// 测试用网关基址（含网关前缀）。
const String testBaseUrl = 'http://provider.test/qtcloud-operation';

/// 测试用身份云基址。
const String testAuthBaseUrl = 'http://auth.test/qtcloud-auth';

/// 测试用访问令牌。
const String testToken = 'test-token';

const Map<String, String> _jsonHeaders = {
  'content-type': 'application/json; charset=utf-8',
};

/// 内存假 provider：按 provider 语义处理读、写、鉴权与常见错误码。
class FakeBackend {
  FakeBackend({
    List<Map<String, dynamic>>? feedbacks,
    List<Map<String, dynamic>>? stories,
    List<Map<String, dynamic>>? relations,
    List<Map<String, dynamic>>? maps,
    List<Map<String, dynamic>>? rules,
    this.qualityViolations = const [],
  }) : feedbacks = [
         for (final item in feedbacks ?? const [feedbackJson])
           Map<String, dynamic>.of(item),
       ],
       stories = [
         for (final item in stories ?? const [storyJson])
           Map<String, dynamic>.of(item),
       ],
       relations = [
         for (final item in relations ?? const [relationJson])
           Map<String, dynamic>.of(item),
       ],
       maps = [
         for (final item in maps ?? const [mapJson])
           Map<String, dynamic>.of(item),
       ],
       rules = [
         for (final item in rules ?? const [ruleJson, storyRuleJson])
           Map<String, dynamic>.of(item),
       ];

  static const String _user = 'u-1';
  static const String _stamp = '2026-12-21T10:00:00+08:00';

  final List<Map<String, dynamic>> feedbacks;
  final List<Map<String, dynamic>> stories;
  final List<Map<String, dynamic>> relations;
  final List<Map<String, dynamic>> maps;
  final List<Map<String, dynamic>> rules;

  /// 非空时，反馈、故事、关联的写入一律返回 `422 quality_rejected`。
  final List<Map<String, String>> qualityViolations;

  /// 收到的请求，便于断言方法、路径与请求头。
  final List<http.Request> requests = [];

  int _seq = 100;

  OperationApi api() =>
      OperationApi(baseUrl: testBaseUrl, client: MockClient(_handle));

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);
    final segments = request.url.pathSegments;
    if (segments.length < 2 || segments[0] != 'qtcloud-operation') {
      return _error(404, 'not_found');
    }
    final resource = segments[1];
    final id = segments.length > 2 ? segments[2] : null;
    final method = request.method;
    if (method != 'GET' && !_authorized(request)) {
      return _error(401, 'authorization_required');
    }
    final body = (method == 'POST' || method == 'PUT')
        ? _decodeBody(request)
        : const <String, dynamic>{};
    if (method != 'GET' &&
        qualityViolations.isNotEmpty &&
        (resource == 'feedbacks' ||
            resource == 'stories' ||
            resource == 'relations')) {
      return _json({
        'error': 'quality_rejected',
        'message': qualityViolations
            .map((v) => '${v['rule']}：${v['reason']}')
            .join('；'),
        'violations': qualityViolations,
      }, 422);
    }
    if (resource == 'feedbacks') return _feedbacks(method, id, body);
    if (resource == 'stories') return _stories(method, id, body);
    if (resource == 'relations') return _relations(method, id, body);
    if (resource == 'maps') return _maps(method, id, body);
    if (resource == 'rules') {
      return _rules(method, id, body, request.url.queryParameters['target']);
    }
    return _error(404, 'not_found');
  }

  bool _authorized(http.Request request) {
    for (final entry in request.headers.entries) {
      if (entry.key.toLowerCase() == 'authorization') {
        return entry.value == 'Bearer $testToken';
      }
    }
    return false;
  }

  Map<String, dynamic> _decodeBody(http.Request request) {
    if (request.body.isEmpty) return {};
    final decoded = jsonDecode(request.body);
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  bool _nonEmpty(Object? value) => value is String && value.trim().isNotEmpty;

  Map<String, dynamic>? _find(List<Map<String, dynamic>> rows, String? id) {
    if (id == null) return null;
    for (final row in rows) {
      if (row['id'] == id) return row;
    }
    return null;
  }

  http.Response _feedbacks(
    String method,
    String? id,
    Map<String, dynamic> body,
  ) {
    if (method == 'GET') {
      if (id == null) return _json(feedbacks);
      final item = _find(feedbacks, id);
      return item == null ? _error(404, 'not_found') : _json(item);
    }
    if (method == 'POST') {
      if (!_nonEmpty(body['content'])) return _error(400, 'invalid_request');
      final record = <String, dynamic>{
        'id': 'f-${++_seq}',
        'content': body['content'],
        'created_by': _user,
        'updated_by': _user,
        'created_at': _stamp,
        'updated_at': _stamp,
        if (_nonEmpty(body['business'])) 'business': body['business'],
        if (_nonEmpty(body['product'])) 'product': body['product'],
      };
      feedbacks.add(record);
      return _json(record, 201);
    }
    final index = feedbacks.indexWhere((row) => row['id'] == id);
    if (index < 0) return _error(404, 'not_found');
    final record = feedbacks[index];
    if (record['created_by'] != _user) return _error(403, 'not_author');
    if (method == 'PUT') {
      if (body.containsKey('content')) {
        if (!_nonEmpty(body['content'])) {
          return _error(400, 'invalid_request');
        }
        record['content'] = body['content'];
      }
      if (body.containsKey('business')) {
        if (_nonEmpty(body['business'])) {
          record['business'] = body['business'];
        } else {
          record.remove('business');
        }
      }
      if (body.containsKey('product')) {
        if (_nonEmpty(body['product'])) {
          record['product'] = body['product'];
        } else {
          record.remove('product');
        }
      }
      record['updated_by'] = _user;
      record['updated_at'] = _stamp;
      return _json(record);
    }
    if (method == 'DELETE') {
      feedbacks.removeAt(index);
      return http.Response('', 204);
    }
    return _error(405, 'method_not_allowed');
  }

  http.Response _stories(String method, String? id, Map<String, dynamic> body) {
    if (method == 'GET') {
      if (id == null) return _json(stories);
      final item = _find(stories, id);
      return item == null ? _error(404, 'not_found') : _json(item);
    }
    if (method == 'POST') {
      final content = _parseStory(body);
      if (content == null) return _error(400, 'invalid_request');
      final record = <String, dynamic>{
        'id': 's-${++_seq}',
        ...content,
        'created_by': _user,
        'updated_by': _user,
        'created_at': _stamp,
        'updated_at': _stamp,
        if (_nonEmpty(body['business'])) 'business': body['business'],
        if (_nonEmpty(body['product'])) 'product': body['product'],
      };
      stories.add(record);
      return _json(record, 201);
    }
    final index = stories.indexWhere((row) => row['id'] == id);
    if (index < 0) return _error(404, 'not_found');
    final record = stories[index];
    if (record['created_by'] != _user) return _error(403, 'not_author');
    if (method == 'PUT') {
      final content = _parseStory(body);
      if (content == null) return _error(400, 'invalid_request');
      record['name'] = content['name'];
      record['label'] = content['label'];
      record['story'] = content['story'];
      record['criteria'] = content['criteria'];
      if (_nonEmpty(body['business'])) {
        record['business'] = body['business'];
      } else {
        record.remove('business');
      }
      if (_nonEmpty(body['product'])) {
        record['product'] = body['product'];
      } else {
        record.remove('product');
      }
      record['updated_by'] = _user;
      record['updated_at'] = _stamp;
      return _json(record);
    }
    if (method == 'DELETE') {
      stories.removeAt(index);
      return http.Response('', 204);
    }
    return _error(405, 'method_not_allowed');
  }

  Map<String, dynamic>? _parseStory(Map<String, dynamic> body) {
    if (!_nonEmpty(body['name']) || !_nonEmpty(body['label'])) return null;
    final rawStory = body['story'];
    if (rawStory is! Map) return null;
    final story = <String, dynamic>{
      'who': rawStory['who'],
      'what': rawStory['what'],
      'why': rawStory['why'],
    };
    if (!_nonEmpty(story['who']) ||
        !_nonEmpty(story['what']) ||
        !_nonEmpty(story['why'])) {
      return null;
    }
    final rawCriteria = body['criteria'];
    if (rawCriteria is! List || rawCriteria.isEmpty) return null;
    final criteria = <Map<String, dynamic>>[];
    for (final raw in rawCriteria) {
      if (raw is! Map) return null;
      if (!_nonEmpty(raw['given']) || !_nonEmpty(raw['then'])) return null;
      criteria.add({
        'given': raw['given'],
        if (raw['when'] is String && (raw['when'] as String).isNotEmpty)
          'when': raw['when'],
        'then': raw['then'],
      });
    }
    return {
      'name': body['name'],
      'label': body['label'],
      'story': story,
      'criteria': criteria,
    };
  }

  http.Response _relations(
    String method,
    String? id,
    Map<String, dynamic> body,
  ) {
    if (method == 'GET') {
      if (id == null) return _json(relations);
      final item = _find(relations, id);
      return item == null ? _error(404, 'not_found') : _json(item);
    }
    if (method == 'POST') {
      final feedbackId = body['feedback_id'];
      final storyId = body['story_id'];
      if (!_nonEmpty(feedbackId) || !_nonEmpty(storyId)) {
        return _error(400, 'invalid_request');
      }
      if (_find(feedbacks, feedbackId as String) == null ||
          _find(stories, storyId as String) == null) {
        return _error(400, 'invalid_request');
      }
      for (final row in relations) {
        if (row['feedback_id'] == feedbackId && row['story_id'] == storyId) {
          return _error(409, 'duplicate_relation');
        }
      }
      final record = <String, dynamic>{
        'id': 'r-${++_seq}',
        'feedback_id': feedbackId,
        'story_id': storyId,
        'created_by': _user,
        'updated_by': _user,
        'created_at': _stamp,
        'updated_at': _stamp,
      };
      relations.add(record);
      return _json(record, 201);
    }
    final index = relations.indexWhere((row) => row['id'] == id);
    if (index < 0) return _error(404, 'not_found');
    if (relations[index]['created_by'] != _user) {
      return _error(403, 'not_author');
    }
    if (method == 'DELETE') {
      relations.removeAt(index);
      return http.Response('', 204);
    }
    return _error(405, 'method_not_allowed');
  }

  http.Response _maps(String method, String? id, Map<String, dynamic> body) {
    if (method == 'GET') {
      if (id == null) return _json(maps);
      final item = _find(maps, id);
      return item == null ? _error(404, 'not_found') : _json(item);
    }
    if (method == 'POST') {
      final content = _parseMap(body);
      if (content == null) return _error(400, 'invalid_request');
      final business = _nonEmpty(body['business'])
          ? (body['business'] as String).trim()
          : '';
      final product = _nonEmpty(body['product'])
          ? (body['product'] as String).trim()
          : '';
      if (business.isEmpty || product.isEmpty) {
        return _error(400, 'invalid_request');
      }
      if (maps.any(
        (row) => row['business'] == business && row['product'] == product,
      )) {
        return _error(409, 'duplicate_map');
      }
      final record = <String, dynamic>{
        'id': 'map-${++_seq}',
        ...content,
        'created_by': _user,
        'updated_by': _user,
        'created_at': _stamp,
        'updated_at': _stamp,
        'business': business,
        'product': product,
      };
      maps.add(record);
      return _json(record, 201);
    }
    final index = maps.indexWhere((row) => row['id'] == id);
    if (index < 0) return _error(404, 'not_found');
    final record = maps[index];
    if (record['created_by'] != _user) return _error(403, 'not_author');
    if (method == 'PUT') {
      final content = _parseMap(body);
      if (content == null) return _error(400, 'invalid_request');
      final business = _nonEmpty(body['business'])
          ? (body['business'] as String).trim()
          : '';
      final product = _nonEmpty(body['product'])
          ? (body['product'] as String).trim()
          : '';
      if (business.isEmpty || product.isEmpty) {
        return _error(400, 'invalid_request');
      }
      if (maps.any(
        (row) =>
            row['id'] != id &&
            row['business'] == business &&
            row['product'] == product,
      )) {
        return _error(409, 'duplicate_map');
      }
      record['journeys'] = content['journeys'];
      record['placements'] = content['placements'];
      record['business'] = business;
      record['product'] = product;
      record['updated_by'] = _user;
      record['updated_at'] = _stamp;
      return _json(record);
    }
    if (method == 'DELETE') {
      maps.removeAt(index);
      return http.Response('', 204);
    }
    return _error(405, 'method_not_allowed');
  }

  Map<String, dynamic>? _parseMap(Map<String, dynamic> body) {
    final rawJourneys = body['journeys'];
    final rawPlacements = body['placements'];
    if (rawJourneys is! List || rawPlacements is! List) return null;
    final journeys = <Map<String, dynamic>>[];
    for (final raw in rawJourneys) {
      if (raw is! Map || !_nonEmpty(raw['id']) || !_nonEmpty(raw['label'])) {
        return null;
      }
      journeys.add({
        'id': raw['id'],
        'label': raw['label'],
        'parent': raw['parent'],
      });
    }
    final journeyIds = <String>{
      for (final row in journeys) row['id'] as String,
    };
    final placements = <Map<String, dynamic>>[];
    for (final raw in rawPlacements) {
      if (raw is! Map ||
          !_nonEmpty(raw['story_id']) ||
          !_nonEmpty(raw['journey_id'])) {
        return null;
      }
      if (_find(stories, raw['story_id'] as String) == null ||
          !journeyIds.contains(raw['journey_id'])) {
        return null;
      }
      placements.add({
        'story_id': raw['story_id'],
        'journey_id': raw['journey_id'],
      });
    }
    return {'journeys': journeys, 'placements': placements};
  }

  http.Response _rules(
    String method,
    String? id,
    Map<String, dynamic> body,
    String? target,
  ) {
    if (method == 'GET') {
      if (id == null) {
        final rows = (target == null || target.isEmpty)
            ? rules
            : rules.where((row) => row['target'] == target).toList();
        return _json(rows);
      }
      final item = _find(rules, id);
      return item == null ? _error(404, 'not_found') : _json(item);
    }
    if (method == 'POST') return _saveRule(null, body);
    final index = rules.indexWhere((row) => row['id'] == id);
    if (index < 0) return _error(404, 'not_found');
    if (method == 'PUT') return _saveRule(index, body);
    if (method == 'DELETE') {
      rules.removeAt(index);
      return http.Response('', 204);
    }
    return _error(405, 'method_not_allowed');
  }

  http.Response _saveRule(int? index, Map<String, dynamic> body) {
    final target = body['target'];
    final key = body['key'];
    final title = body['title'];
    final question = body['question'];
    const targets = ['feedback', 'story', 'relation', 'map'];
    if (target is! String ||
        !targets.contains(target) ||
        !_nonEmpty(key) ||
        !_nonEmpty(title) ||
        !_nonEmpty(question)) {
      return _error(400, 'invalid_request');
    }
    final excludeId = index == null ? null : rules[index]['id'];
    if (rules.any((row) => row['key'] == key && row['id'] != excludeId)) {
      return _error(409, 'duplicate_rule');
    }
    final severity = _nonEmpty(body['severity']) ? body['severity'] : 'hard';
    if (severity != 'hard' && severity != 'soft') {
      return _error(400, 'invalid_request');
    }
    if (index == null) {
      final record = <String, dynamic>{
        'id': 'rule-${++_seq}',
        'target': target,
        'key': key,
        'title': title,
        'question': question,
        'severity': severity,
        'created_by': _user,
        'updated_by': _user,
        'created_at': _stamp,
        'updated_at': _stamp,
      };
      rules.add(record);
      return _json(record, 201);
    }
    final record = rules[index];
    record['target'] = target;
    record['key'] = key;
    record['title'] = title;
    record['question'] = question;
    record['severity'] = severity;
    record['updated_by'] = _user;
    record['updated_at'] = _stamp;
    return _json(record);
  }

  http.Response _json(Object? data, [int status = 200]) =>
      http.Response(jsonEncode(data), status, headers: _jsonHeaders);

  http.Response _error(int status, String code) =>
      http.Response('{"error":"$code"}', status, headers: _jsonHeaders);
}

/// 构造走假 provider 的客户端（无共享状态的只读便捷入口）。
OperationApi fakeApi({
  List<Map<String, dynamic>> feedbacks = const [feedbackJson],
  List<Map<String, dynamic>> stories = const [storyJson],
  List<Map<String, dynamic>> relations = const [relationJson],
  List<Map<String, dynamic>> maps = const [mapJson],
  List<Map<String, dynamic>> rules = const [ruleJson, storyRuleJson],
}) {
  return FakeBackend(
    feedbacks: feedbacks,
    stories: stories,
    relations: relations,
    maps: maps,
    rules: rules,
  ).api();
}

/// 构造走假身份云的客户端：只认 [testToken]。
AuthApi fakeAuthApi() => AuthApi(
  baseUrl: testAuthBaseUrl,
  client: MockClient((request) async {
    final matches = request.headers.entries
        .where((entry) => entry.key.toLowerCase() == 'authorization')
        .map((entry) => entry.value)
        .toList();
    final header = matches.isEmpty ? null : matches.first;
    if (request.url.path == '/qtcloud-auth/userinfo' &&
        header == 'Bearer $testToken') {
      return http.Response(
        jsonEncode({'sub': 'u-1', 'username': 'tester', 'nickname': '测试员'}),
        200,
        headers: _jsonHeaders,
      );
    }
    return http.Response(
      '{"error":"authorization_required"}',
      401,
      headers: _jsonHeaders,
    );
  }),
);
