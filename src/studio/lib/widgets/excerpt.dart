/// 取正文首个非空行做摘要，超长截断。
String excerptOf(String content, {int max = 80}) {
  final first = content
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  return first.length > max ? '${first.substring(0, max)}…' : first;
}

/// 取 ISO 8601 时间戳的日期部分（YYYY-MM-DD），不足 10 位时原样返回。
String dateOf(String stamp) =>
    stamp.length >= 10 ? stamp.substring(0, 10) : stamp;
