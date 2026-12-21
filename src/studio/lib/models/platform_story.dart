import 'package:quanttide_operation/quanttide_operation.dart';

/// 平台层用户故事记录：标准库 [Story] 加平台层 `business`／`product` 标记。
class PlatformStory {
  /// 构造平台层用户故事记录。
  const PlatformStory({required this.story, this.business, this.product});

  /// 标准库用户故事本体。
  final Story story;

  /// 平台层业务标记。
  final String? business;

  /// 平台层产品标记。
  final String? product;

  /// 故事唯一标识。
  String get id => story.id;

  /// 故事 slug。
  String get name => story.name;

  /// 故事名。
  String get label => story.label;

  /// 三段式：谁、什么、为什么。
  StoryBody get body => story.story;

  /// 验收条件。
  List<Criterion> get criteria => story.criteria;

  /// 从 provider 返回的 JSON 解析。
  factory PlatformStory.fromJson(Map<String, dynamic> json) => PlatformStory(
        story: Story.fromJson(json),
        business: json['business'] as String?,
        product: json['product'] as String?,
      );
}
