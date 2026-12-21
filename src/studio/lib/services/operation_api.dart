import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_feedback.dart';
import '../models/platform_story.dart';

/// 运营云 provider 网关默认基址，与 lite、cli 同源。
const String defaultOperationApiBaseUrl =
    'https://api.quanttide.com/qtcloud-operation';

/// 构建期覆盖基址，未设置时走生产网关。
const String _apiBaseUrlFromEnv = String.fromEnvironment(
  'QTCLOUD_OPERATION_API_BASE_URL',
  defaultValue: defaultOperationApiBaseUrl,
);

/// provider 只读客户端。
///
/// 当前只接公开读端点：`GET /feedbacks`、`GET /stories`、`GET /relations`。
/// 写入需要 qtcloud-auth 登录态，尚未接入。
class OperationApi {
  /// 构造客户端；可注入 [baseUrl] 与 [client] 以便测试。
  OperationApi({String? baseUrl, http.Client? client})
      : baseUrl = (baseUrl ?? _apiBaseUrlFromEnv).replaceAll(
          RegExp(r'/+$'),
          '',
        ),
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

  Future<List<dynamic>> _getList(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    final response = await _client.get(
      uri,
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

  OperationApiException _errorFrom(http.Response response) {
    String? code;
    String detail = '';
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final rawCode = decoded['error'];
        if (rawCode is String) code = rawCode;
        final rawMessage = decoded['message'];
        if (rawMessage is String && rawMessage.isNotEmpty) detail = rawMessage;
      }
    } catch (_) {
      // 响应不是 JSON 时退回原文。
    }
    if (detail.isEmpty) detail = code ?? response.body.trim();
    final message = detail.isEmpty
        ? '加载失败（HTTP ${response.statusCode}）'
        : '加载失败（HTTP ${response.statusCode}）：$detail';
    return OperationApiException(response.statusCode, message, code: code);
  }
}

/// provider 请求失败。
class OperationApiException implements Exception {
  /// 构造异常。
  const OperationApiException(this.statusCode, this.message, {this.code});

  /// HTTP 状态码。
  final int statusCode;

  /// 可读错误信息。
  final String message;

  /// provider 返回的错误码，如 `not_found`、`not_author`。
  final String? code;

  @override
  String toString() => message;
}
