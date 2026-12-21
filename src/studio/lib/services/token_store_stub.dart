/// 非 Web 平台的令牌存储：不持久化，仅本次会话有效。
String? read(String key) => null;

void write(String key, String token) {}

void clear(String key) {}
