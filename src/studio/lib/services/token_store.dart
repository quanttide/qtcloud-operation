import 'token_store_stub.dart'
    if (dart.library.js_interop) 'token_store_web.dart'
    as impl;

/// 访问令牌的本地存储：Web 端写浏览器 localStorage，其余平台仅存内存。
class TokenStore {
  static const _key = 'qtcloud_token';

  /// 读取已保存的令牌。
  static String? read() => impl.read(_key);

  /// 保存令牌。
  static void write(String token) => impl.write(_key, token);

  /// 清除令牌。
  static void clear() => impl.clear(_key);
}
