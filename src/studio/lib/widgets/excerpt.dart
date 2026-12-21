/// 取正文首个非空行做摘要，超长截断。
String excerptOf(String content, {int max = 80}) {
  final first = content
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  return first.length > max ? '${first.substring(0, max)}…' : first;
}
