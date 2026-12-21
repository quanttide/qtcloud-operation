import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_story.dart';
import '../models/platform_story_map.dart';
import '../services/operation_api.dart';
import '../theme.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/excerpt.dart';
import '../widgets/map_form_dialog.dart';
import '../widgets/studio_ui.dart';

/// 画布边框与分组底，按地图页规格固定，不并入全局主题。
const Color _nodeLine = Color(0xFFE8EAED);
const Color _rowLine = Color(0xFFF0F2F5);
const Color _groupBg = Color(0xFFF8F9FA);

/// 旅程列宽与列间距。
const double _columnWidth = 240;
const double _columnGap = 16;

/// 用户故事地图详情：独立页面，横轴是旅程顺序，纵向是层级与优先级。
class MapDetailPage extends StatefulWidget {
  /// 构造地图详情页。
  const MapDetailPage({
    super.key,
    required this.api,
    required this.token,
    required this.map,
    required this.stories,
  });

  /// provider 客户端。
  final OperationApi api;

  /// 访问令牌；写入需要登录。
  final String? token;

  /// 当前地图。
  final PlatformStoryMap map;

  /// 可回指的用户故事。
  final List<PlatformStory> stories;

  @override
  State<MapDetailPage> createState() => _MapDetailPageState();
}

class _MapDetailPageState extends State<MapDetailPage> {
  late PlatformStoryMap _map = widget.map;
  late final Map<String, PlatformStory> _storiesById = {
    for (final story in widget.stories) story.id: story,
  };
  bool _busy = false;

  bool get _loggedIn => (widget.token ?? '').isNotEmpty;

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit() async {
    if (!_loggedIn) {
      _showMessage('写入需要登录，请先在右上角登录。');
      return;
    }
    final draft = await showDialog<MapDraft>(
      context: context,
      builder: (context) =>
          MapFormDialog(initial: _map, stories: _storiesById.values.toList()),
    );
    if (draft == null || !mounted) return;
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.api.updateMap(
        _map.id,
        journeys: draft.journeys,
        placements: draft.placements,
        business: draft.business,
        product: draft.product,
        token: widget.token,
      );
      if (!mounted) return;
      setState(() => _map = updated);
      _showMessage('已更新地图');
    } catch (err) {
      if (mounted) await showApiError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (!_loggedIn) {
      _showMessage('写入需要登录，请先在右上角登录。');
      return;
    }
    final ok = await confirmAction(
      context,
      title: '删除地图',
      message: '删除后不可恢复；故事本身不会删除。确认删除这张地图？',
      confirmLabel: '删除',
    );
    if (!ok || !mounted) return;
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.api.deleteMap(_map.id, token: widget.token);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (err) {
      if (mounted) await showApiError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _criterionText(Criterion criterion) {
    final when = criterion.when;
    final whenPart = when == null || when.isEmpty ? '' : '当 $when，';
    return '给定 ${criterion.given}，$whenPart则应 ${criterion.then}';
  }

  void _openStory(PlatformStory story) {
    final tags = [
      story.business ?? '',
      story.product ?? '',
    ].where((s) => s.isNotEmpty).join(' · ');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StudioDetailDialog(
        icon: Icons.menu_book_outlined,
        title: story.label,
        subtitle: tags.isEmpty ? '用户故事' : '用户故事 · $tags',
        sections: [
          StudioDetailSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StudioSectionTitle(title: '故事描述'),
                const SizedBox(height: 16),
                StudioInfoField(label: '谁', value: story.body.who),
                StudioInfoField(label: '做什么', value: story.body.what),
                StudioInfoField(label: '为什么', value: story.body.why),
              ],
            ),
          ),
          StudioDetailSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioSectionTitle(
                  title: '验收标准',
                  badge: '${story.criteria.length} 条',
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < story.criteria.length; i++)
                  StudioCriterionTile(
                    index: i + 1,
                    text: _criterionText(story.criteria[i]),
                  ),
              ],
            ),
          ),
        ],
        techMeta: '${tags.isEmpty ? '未标记业务 · 未标记产品' : tags}\nID: ${story.id}',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 浏览态顶部信息栏：地图名、故事数、旅程段数与更新时间、更多操作。
  Widget _appBar() {
    final date = dateOf(_map.updatedAt);
    final title = _map.scope.isEmpty ? '用户故事地图' : _map.scope;
    final subtitle =
        '用户故事地图 · ${_map.journeys.length} 段旅程'
        '${date.isEmpty ? '' : ' · 更新 $date'}';
    return Container(
      height: 56,
      padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _nodeLine)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '返回',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back, size: 20),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: StudioColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    StudioPill(
                      text: '${_map.placements.length} 条故事',
                      tone: StudioPillTone.blue,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.2,
                    color: StudioColors.subtle,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '地图操作',
            icon: const Icon(Icons.more_horiz),
            onSelected: (value) {
              if (value == 'edit') {
                _edit();
              } else {
                _delete();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('编辑'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: StudioColors.red,
                    ),
                    SizedBox(width: 8),
                    Text('删除', style: TextStyle(color: StudioColors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Journey> _roots() {
    final roots = _map.journeys.where((j) => j.parent == null).toList();
    return roots.isEmpty ? _map.journeys : roots;
  }

  List<Journey> _childrenOf(String journeyId) {
    return _map.journeys.where((j) => j.parent == journeyId).toList();
  }

  List<String> _placementsIn(String journeyId) {
    return [
      for (final placement in _map.placements)
        if (placement.journeyId == journeyId) placement.storyId,
    ];
  }

  /// 故事单元格：只放 `label`，点开回故事详情；引用失效时保留位置并可去编辑。
  Widget _storyCell(String storyId) {
    final story = _storiesById[storyId];
    final cell = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: story == null ? _edit : () => _openStory(story),
        borderRadius: BorderRadius.circular(4),
        hoverColor: StudioColors.blueSoft.withValues(alpha: 0.5),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: story == null
                  ? StudioColors.red.withValues(alpha: 0.35)
                  : _nodeLine,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            story?.label ?? '（故事不存在）',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: story == null ? StudioColors.red : StudioColors.ink,
            ),
          ),
        ),
      ),
    );
    if (story != null) return cell;
    return Tooltip(message: '故事不存在，编辑地图可移除这条引用', child: cell);
  }

  /// 子旅程分组：缩进与浅底表达层级，不再套大卡片。
  Widget _childGroup(Journey journey) {
    final stories = _placementsIn(journey.id);
    final children = _childrenOf(journey.id);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: _groupBg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.subdirectory_arrow_right,
                size: 14,
                color: StudioColors.subtle,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  journey.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final storyId in stories)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _storyCell(storyId),
            ),
          for (final child in children) _childGroup(child),
          if (stories.isEmpty && children.isEmpty) _emptyNode(),
        ],
      ),
    );
  }

  Widget _emptyNode() {
    return const Padding(
      padding: EdgeInsets.only(top: 2, bottom: 2),
      child: Text(
        '暂无故事',
        style: TextStyle(fontSize: 11, color: StudioColors.subtle),
      ),
    );
  }

  /// 旅程节点：一级是带边框的分组容器，标题区约 44px。
  Widget _journeyColumn(Journey journey, int index) {
    final stories = _placementsIn(journey.id);
    final children = _childrenOf(journey.id);
    return Container(
      width: _columnWidth,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _nodeLine),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 44,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _rowLine)),
            ),
            child: Row(
              children: [
                Text(
                  '${index + 1 < 10 ? '0' : ''}${index + 1}',
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.8,
                    color: StudioColors.subtle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    journey.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: StudioColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final storyId in stories)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _storyCell(storyId),
                  ),
                for (final child in children) _childGroup(child),
                if (stories.isEmpty && children.isEmpty) _emptyNode(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 空地图：说明一句，并给出进入编辑的入口。
  Widget _emptyMap() {
    final editable = _loggedIn && !_busy;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '地图还没有组织用户故事',
          style: TextStyle(fontSize: 13, color: StudioColors.muted),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: editable ? _edit : null,
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('编辑地图'),
        ),
      ],
    );
  }

  /// 二维画布：横向按旅程顺序铺列，纵向按层级与优先级伸展，列高由内容决定。
  Widget _canvas() {
    final roots = _roots();
    if (roots.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Align(alignment: Alignment.topLeft, child: _emptyMap()),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < roots.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    right: i == roots.length - 1 ? 0 : _columnGap,
                  ),
                  child: _journeyColumn(roots[i], i),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _appBar(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Text(
                '用户旅程顺序 →',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.4,
                  color: StudioColors.subtle.withValues(alpha: 0.9),
                ),
              ),
            ),
            Expanded(child: _canvas()),
          ],
        ),
      ),
    );
  }
}
