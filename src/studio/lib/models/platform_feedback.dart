import 'package:quanttide_operation/quanttide_operation.dart';

/// 平台层反馈记录：标准库 [Feedback] 加平台层 `business`／`product` 标记。
///
/// `business`、`product` 是 provider 的平台层自由字段，不进标准库；
/// 空值不出现在 JSON 里，读出来为 null。
class PlatformFeedback {
  /// 构造平台层反馈记录。
  const PlatformFeedback({required this.feedback, this.business, this.product});

  /// 标准库反馈本体。
  final Feedback feedback;

  /// 平台层业务标记。
  final String? business;

  /// 平台层产品标记。
  final String? product;

  /// 反馈唯一标识。
  String get id => feedback.id;

  /// 反馈原话。
  String get content => feedback.content;

  /// 从 provider 返回的 JSON 解析。
  factory PlatformFeedback.fromJson(Map<String, dynamic> json) =>
      PlatformFeedback(
        feedback: Feedback.fromJson(json),
        business: json['business'] as String?,
        product: json['product'] as String?,
      );
}
