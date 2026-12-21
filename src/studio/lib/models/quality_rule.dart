/// 质检规则：provider `/rules` 的平台记录。
///
/// 规则按 `target` 分四层（feedback／story／relation／map），是共享标准：
/// 读公开，登录即可改删，不按建档人限制。
class QualityRule {
  /// 构造质检规则。
  const QualityRule({
    required this.id,
    required this.target,
    required this.key,
    required this.title,
    required this.question,
    required this.severity,
    required this.createdBy,
    required this.createdAt,
    required this.updatedBy,
    required this.updatedAt,
  });

  /// 规则 ID。
  final String id;

  /// 对象层：`feedback`、`story`、`relation` 或 `map`。
  final String target;

  /// 规则键（全局唯一）。
  final String key;

  /// 规则标题。
  final String title;

  /// 判定问题。
  final String question;

  /// 处置力度：`hard` 或 `soft`。
  final String severity;

  /// 建档人。
  final String createdBy;

  /// 建档时间。
  final String createdAt;

  /// 更新人。
  final String updatedBy;

  /// 更新时间。
  final String updatedAt;

  /// 从 provider 返回的 JSON 解析。
  factory QualityRule.fromJson(Map<String, dynamic> json) => QualityRule(
    id: json['id'] as String? ?? '',
    target: json['target'] as String? ?? '',
    key: json['key'] as String? ?? '',
    title: json['title'] as String? ?? '',
    question: json['question'] as String? ?? '',
    severity: json['severity'] as String? ?? '',
    createdBy: json['created_by'] as String? ?? '',
    createdAt: json['created_at'] as String? ?? '',
    updatedBy: json['updated_by'] as String? ?? '',
    updatedAt: json['updated_at'] as String? ?? '',
  );

  /// 对象层的中文名。
  static String targetLabel(String target) => switch (target) {
    'feedback' => '反馈',
    'story' => '故事',
    'relation' => '关联',
    'map' => '地图',
    _ => target,
  };

  /// 处置力度的中文名。
  static String severityLabel(String severity) => switch (severity) {
    'hard' => '硬性',
    'soft' => '软性',
    _ => severity,
  };
}

/// 质检判定出来的一条违规：规则键与理由。
class QualityViolation {
  /// 构造违规项。
  const QualityViolation({required this.rule, required this.reason});

  /// 违规的规则键。
  final String rule;

  /// 中文理由。
  final String reason;

  /// 从 provider `violations` 数组的元素解析。
  factory QualityViolation.fromJson(Map<String, dynamic> json) =>
      QualityViolation(
        rule: json['rule'] as String? ?? '',
        reason: json['reason'] as String? ?? '',
      );
}
