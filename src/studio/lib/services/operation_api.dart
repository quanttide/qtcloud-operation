import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_feedback.dart';
import '../models/platform_story.dart';
import '../models/platform_story_map.dart';
import '../models/quality_rule.dart';

/// 运营云 provider 网关默认基址，与 lite、cli 同源。
const String defaultOperationApiBaseUrl =
    'https://api.quanttide.com/qtcloud-operation';

/// 构建期覆盖基址，未设置时走生产网关。
const String _apiBaseUrlFromEnv = String.fromEnvironment(
  'QTCLOUD_OPERATION_API_BASE_URL',
  defaultValue: defaultOperationApiBaseUrl,
);

/// provider 客户端。
///
/// 读端点公开；写端点需要 qtcloud-auth 访问令牌，
/// 调用时以 `Authorization: Bearer <token>` 发送。
class OperationApi {
  /// 构造客户端；可注入 [baseUrl] 与 [client] 以便测试。
  OperationApi({String? baseUrl, http.Client? client})
    : baseUrl = (baseUrl ?? _apiBaseUrlFromEnv).replaceAll(RegExp(r'/+$'), ''),
      _client = client ?? http.Client();

  /// 请求基址（不带尾部斜杠）。
  final String baseUrl;

  final http.Client _client;

  /// 读取全部反馈。
  Future<List<PlatformFeedback>> fetchFeedbacks() async {
    final rows = await _getList('/feedbacks');
    return rows
        .map((e) => PlatformFeedback.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 读取全部用户故事。
  Future<List<PlatformStory>> fetchStories() async {
    final rows = await _getList('/stories');
    return rows
        .map((e) => PlatformStory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 读取全部反馈—用户故事关联。
  Future<List<FeedbackToStory>> fetchRelations() async {
    final rows = await _getList('/relations');
    return rows
        .map((e) => FeedbackToStory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 读取全部用户故事地图。
  Future<List<PlatformStoryMap>> fetchMaps() async {
    final rows = await _getList('/maps');
    return rows
        .map((e) => PlatformStoryMap.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 新建用户故事地图。
  Future<PlatformStoryMap> createMap({
    required List<Journey> journeys,
    required List<Placement> placements,
    String? business,
    String? product,
    String? token,
  }) async {
    final json = await _sendJson(
      'POST',
      '/maps',
      body: _mapBody(
        journeys: journeys,
        placements: placements,
        business: business,
        product: product,
      ),
      token: token,
    );
    return PlatformStoryMap.fromJson(json);
  }

  /// 更新用户故事地图（整份替换旅程骨架与落点）。
  Future<PlatformStoryMap> updateMap(
    String id, {
    required List<Journey> journeys,
    required List<Placement> placements,
    String? business,
    String? product,
    String? token,
  }) async {
    final json = await _sendJson(
      'PUT',
      '/maps/${Uri.encodeComponent(id)}',
      body: _mapBody(
        journeys: journeys,
        placements: placements,
        business: business,
        product: product,
      ),
      token: token,
    );
    return PlatformStoryMap.fromJson(json);
  }

  /// 删除用户故事地图。
  Future<void> deleteMap(String id, {String? token}) async {
    await _send('DELETE', '/maps/${Uri.encodeComponent(id)}', token: token);
  }

  /// 新建反馈。
  Future<PlatformFeedback> createFeedback({
    required String content,
    String? business,
    String? product,
    String? token,
  }) async {
    final body = <String, dynamic>{'content': content};
    if (business != null && business.isNotEmpty) body['business'] = business;
    if (product != null && product.isNotEmpty) body['product'] = product;
    final json = await _sendJson(
      'POST',
      '/feedbacks',
      body: body,
      token: token,
    );
    return PlatformFeedback.fromJson(json);
  }

  /// 局部更新反馈；只发送传入的字段。
  Future<PlatformFeedback> updateFeedback(
    String id, {
    String? content,
    String? business,
    String? product,
    String? token,
  }) async {
    final body = <String, dynamic>{};
    if (content != null) body['content'] = content;
    if (business != null) body['business'] = business;
    if (product != null) body['product'] = product;
    final json = await _sendJson(
      'PUT',
      '/feedbacks/${Uri.encodeComponent(id)}',
      body: body,
      token: token,
    );
    return PlatformFeedback.fromJson(json);
  }

  /// 删除反馈。
  Future<void> deleteFeedback(String id, {String? token}) async {
    await _send(
      'DELETE',
      '/feedbacks/${Uri.encodeComponent(id)}',
      token: token,
    );
  }

  /// 新建用户故事。
  Future<PlatformStory> createStory({
    required String name,
    required String label,
    required StoryBody story,
    required List<Criterion> criteria,
    String? business,
    String? product,
    String? token,
  }) async {
    final json = await _sendJson(
      'POST',
      '/stories',
      body: _storyBody(
        name: name,
        label: label,
        story: story,
        criteria: criteria,
        business: business ?? '',
        product: product ?? '',
      ),
      token: token,
    );
    return PlatformStory.fromJson(json);
  }

  /// 更新用户故事（整份替换，含平台层标记）。
  Future<PlatformStory> updateStory(
    String id, {
    required String name,
    required String label,
    required StoryBody story,
    required List<Criterion> criteria,
    String? business,
    String? product,
    String? token,
  }) async {
    final json = await _sendJson(
      'PUT',
      '/stories/${Uri.encodeComponent(id)}',
      body: _storyBody(
        name: name,
        label: label,
        story: story,
        criteria: criteria,
        business: business ?? '',
        product: product ?? '',
      ),
      token: token,
    );
    return PlatformStory.fromJson(json);
  }

  /// 删除用户故事。
  Future<void> deleteStory(String id, {String? token}) async {
    await _send('DELETE', '/stories/${Uri.encodeComponent(id)}', token: token);
  }

  /// 建立反馈—用户故事关联。
  Future<FeedbackToStory> createRelation({
    required String feedbackId,
    required String storyId,
    String? token,
  }) async {
    final json = await _sendJson(
      'POST',
      '/relations',
      body: {'feedback_id': feedbackId, 'story_id': storyId},
      token: token,
    );
    return FeedbackToStory.fromJson(json);
  }

  /// 断开关联（不删两头）。
  Future<void> deleteRelation(String id, {String? token}) async {
    await _send(
      'DELETE',
      '/relations/${Uri.encodeComponent(id)}',
      token: token,
    );
  }

  /// 读取质检规则；[target] 非空时按 feedback／story／relation／map 过滤。
  Future<List<QualityRule>> fetchRules({String? target}) async {
    final query = (target == null || target.isEmpty)
        ? ''
        : '?target=${Uri.encodeQueryComponent(target)}';
    final rows = await _getList('/rules$query');
    return rows
        .map((e) => QualityRule.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 新建质检规则。
  Future<QualityRule> createRule({
    required String target,
    required String key,
    required String title,
    required String question,
    String? severity,
    String? token,
  }) async {
    final json = await _sendJson(
      'POST',
      '/rules',
      body: _ruleBody(
        target: target,
        key: key,
        title: title,
        question: question,
        severity: severity,
      ),
      token: token,
    );
    return QualityRule.fromJson(json);
  }

  /// 更新质检规则（整条替换可编辑字段）。
  Future<QualityRule> updateRule(
    String id, {
    required String target,
    required String key,
    required String title,
    required String question,
    String? severity,
    String? token,
  }) async {
    final json = await _sendJson(
      'PUT',
      '/rules/${Uri.encodeComponent(id)}',
      body: _ruleBody(
        target: target,
        key: key,
        title: title,
        question: question,
        severity: severity,
      ),
      token: token,
    );
    return QualityRule.fromJson(json);
  }

  /// 删除质检规则。
  Future<void> deleteRule(String id, {String? token}) async {
    await _send('DELETE', '/rules/${Uri.encodeComponent(id)}', token: token);
  }

  Map<String, dynamic> _ruleBody({
    required String target,
    required String key,
    required String title,
    required String question,
    String? severity,
  }) {
    final body = <String, dynamic>{
      'target': target,
      'key': key,
      'title': title,
      'question': question,
    };
    if (severity != null && severity.isNotEmpty) body['severity'] = severity;
    return body;
  }

  Map<String, dynamic> _mapBody({
    required List<Journey> journeys,
    required List<Placement> placements,
    String? business,
    String? product,
  }) {
    final body = <String, dynamic>{
      'journeys': journeys.map((j) => j.toJson()).toList(),
      'placements': placements.map((p) => p.toJson()).toList(),
      'business': business ?? '',
      'product': product ?? '',
    };
    return body;
  }

  Map<String, dynamic> _storyBody({
    required String name,
    required String label,
    required StoryBody story,
    required List<Criterion> criteria,
    required String business,
    required String product,
  }) => {
    'name': name,
    'label': label,
    'story': story.toJson(),
    'criteria': criteria.map((c) => c.toJson()).toList(),
    'business': business,
    'product': product,
  };

  Future<List<dynamic>> _getList(String path) async {
    final response = await _client.get(
      Uri.parse('$baseUrl$path'),
      headers: const {'Accept': 'application/json'},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFrom(response);
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) {
      throw OperationApiException(response.statusCode, '$path 应返回数组');
    }
    return decoded;
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) headers['Content-Type'] = 'application/json';

    late final http.Response response;
    if (method == 'GET') {
      response = await _client.get(uri, headers: headers);
    } else if (method == 'POST') {
      response = await _client.post(
        uri,
        headers: headers,
        body: jsonEncode(body ?? const {}),
      );
    } else if (method == 'PUT') {
      response = await _client.put(
        uri,
        headers: headers,
        body: jsonEncode(body ?? const {}),
      );
    } else if (method == 'DELETE') {
      response = await _client.delete(uri, headers: headers);
    } else {
      throw ArgumentError('不支持的请求方法：$method');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFrom(response);
    }
    return response;
  }

  Future<Map<String, dynamic>> _sendJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final response = await _send(method, path, body: body, token: token);
    final text = utf8.decode(response.bodyBytes);
    if (text.trim().isEmpty) return const {};
    final decoded = jsonDecode(text);
    if (decoded is Map<String, dynamic>) return decoded;
    throw OperationApiException(response.statusCode, '$path 返回的不是 JSON 对象');
  }

  OperationApiException _errorFrom(http.Response response) {
    String? code;
    String detail = '';
    var violations = const <QualityViolation>[];
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final rawCode = decoded['error'];
        if (rawCode is String) code = rawCode;
        final rawMessage = decoded['message'];
        if (rawMessage is String && rawMessage.isNotEmpty) detail = rawMessage;
        final rawViolations = decoded['violations'];
        if (rawViolations is List) {
          violations = [
            for (final raw in rawViolations)
              if (raw is Map<String, dynamic>) QualityViolation.fromJson(raw),
          ];
        }
      }
    } catch (_) {
      // 响应不是 JSON 时退回原文。
    }
    if (detail.isEmpty) detail = code ?? response.body.trim();
    final mapped = switch (code) {
      'authorization_required' => '未登录或登录态失效',
      'not_author' => '只能改自己提交的记录',
      'duplicate_relation' => '这对反馈与用户故事已经连过',
      'duplicate_rule' => '规则 key 已存在',
      'duplicate_map' => '这个业务与产品组合已经有地图了',
      'quality_rejected' => '内容未通过质检',
      'quality_unavailable' => '质检服务不可用，本次写入未保存',
      'invalid_request' => '请求内容不合法',
      'not_found' => '记录不存在',
      _ => null,
    };
    final reason = switch (code) {
      'quality_rejected' when detail.isNotEmpty => '$mapped：$detail',
      'duplicate_map' when detail.isNotEmpty => '$mapped：$detail',
      'invalid_request' when detail.isNotEmpty => '$mapped：$detail',
      _ => mapped ?? detail,
    };
    final suffix = code == null || reason.contains(code) ? '' : '（$code）';
    final message = reason.isEmpty
        ? '请求失败（HTTP ${response.statusCode}）'
        : '请求失败（HTTP ${response.statusCode}）：$reason$suffix';
    return OperationApiException(
      response.statusCode,
      message,
      code: code,
      violations: violations,
    );
  }
}

/// provider 请求失败。
class OperationApiException implements Exception {
  /// 构造异常。
  const OperationApiException(
    this.statusCode,
    this.message, {
    this.code,
    this.violations = const [],
  });

  /// HTTP 状态码。
  final int statusCode;

  /// 可读错误信息。
  final String message;

  /// provider 返回的错误码，如 `not_found`、`not_author`。
  final String? code;

  /// 质检拦截时的违规项（`422 quality_rejected` 才有）。
  final List<QualityViolation> violations;

  @override
  String toString() => message;
}
