import 'package:web/web.dart' as web;

/// Web 端令牌存储：写浏览器 localStorage。
String? read(String key) {
  final value = web.window.localStorage.getItem(key);
  return (value == null || value.isEmpty) ? null : value;
}

void write(String key, String token) {
  web.window.localStorage.setItem(key, token);
}

void clear(String key) {
  web.window.localStorage.removeItem(key);
}
