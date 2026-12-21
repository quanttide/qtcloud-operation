import 'dart:convert';

import 'package:http/http.dart' as http;

/// 身份云网关默认基址，与 cli 复用同一份登录态。
const String defaultAuthApiBaseUrl = 'https://api.quanttide.com/qtcloud-auth';

const String _authBaseUrlFromEnv = String.fromEnvironment(
  'QTCLOUD_AUTH_API_BASE_URL',
  defaultValue: defaultAuthApiBaseUrl,
);

/// `/userinfo` 返回的账号信息。
class UserInfo {
  /// 构造账号信息。
  const UserInfo({required this.sub, this.username, this.nickname});

  /// 账号主体。
  final String sub;

  /// 用户名。
  final String? username;

  /// 昵称。
  final String? nickname;

  /// 用于界面展示的名称。
  String get displayName {
    if ((nickname ?? '').isNotEmpty) return nickname!;
    if ((username ?? '').isNotEmpty) return username!;
    return sub;
  }

  /// 从 `/userinfo` 响应解析。
  factory UserInfo.fromJson(Map<String, dynamic> json) => UserInfo(
    sub: json['sub'] as String? ?? '',
    username: json['username'] as String?,
    nickname: json['nickname'] as String?,
  );
}

/// 身份云客户端：校验访问令牌并取当前账号。
class AuthApi {
  /// 构造客户端；可注入 [baseUrl] 与 [client] 以便测试。
  AuthApi({String? baseUrl, http.Client? client})
    : baseUrl = (baseUrl ?? _authBaseUrlFromEnv).replaceAll(RegExp(r'/+$'), ''),
      _client = client ?? http.Client();

  /// 请求基址（不带尾部斜杠）。
  final String baseUrl;

  final http.Client _client;

  /// 用访问令牌取当前账号。
  Future<UserInfo> fetchUserInfo(String token) async {
    final response = await _client.get(
      Uri.parse('$baseUrl/userinfo'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(
        response.statusCode,
        '身份校验失败（HTTP ${response.statusCode}）',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic> ||
        (decoded['sub'] as String? ?? '').isEmpty) {
      throw const AuthException(200, '身份校验失败：响应缺少 sub');
    }
    return UserInfo.fromJson(decoded);
  }
}

/// 身份校验失败。
class AuthException implements Exception {
  /// 构造异常。
  const AuthException(this.statusCode, this.message);

  /// HTTP 状态码。
  final int statusCode;

  /// 可读错误信息。
  final String message;

  @override
  String toString() => message;
}
