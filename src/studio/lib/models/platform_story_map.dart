import 'package:quanttide_operation/quanttide_operation.dart';

/// 平台层用户故事地图：标准库 [StoryMap] 加平台层 `business`／`product` 标记。
class PlatformStoryMap {
  /// 构造平台层地图记录。
  const PlatformStoryMap({required this.storyMap, this.business, this.product});

  /// 标准库地图本体。
  final StoryMap storyMap;

  /// 平台层业务标记。
  final String? business;

  /// 平台层产品标记。
  final String? product;

  /// 地图唯一标识。
  String get id => storyMap.id;

  /// 用户旅程骨架。
  List<Journey> get journeys => storyMap.journeys;

  /// 故事落点。
  List<Placement> get placements => storyMap.placements;

  /// 最后一次改动时间。
  String get updatedAt => storyMap.updatedAt;

  /// 范围名：业务与产品标记，空时为空串。
  String get scope =>
      [business ?? '', product ?? ''].where((s) => s.isNotEmpty).join(' · ');

  /// 从 provider 返回的 JSON 解析。
  factory PlatformStoryMap.fromJson(Map<String, dynamic> json) =>
      PlatformStoryMap(
        storyMap: StoryMap.fromJson(json),
        business: json['business'] as String?,
        product: json['product'] as String?,
      );
}
