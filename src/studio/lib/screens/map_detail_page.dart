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

  List<String> _placementsIn(String journeyId) {
    return [
      for (final placement in _map.placements)
        if (placement.journeyId == journeyId) placement.storyId,
    ];
  }

  List<Journey> _roots() {
    final roots = _map.journeys.where((j) => j.parent == null).toList();
    return roots.isEmpty ? _map.journeys : roots;
  }

  Widget _storyCell(String storyId, int depth) {
    final story = _storiesById[storyId];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: story == null ? null : () => _openStory(story),
        hoverColor: StudioColors.blueSoft.withValues(alpha: 0.55),
        child: Container(
          padding: EdgeInsets.fromLTRB(18 + depth * 14, 11, 18, 11),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFF0F2F6))),
          ),
          child: Text(
            story?.label ?? '（故事不存在）',
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: story == null ? StudioColors.subtle : StudioColors.ink,
            ),
          ),
        ),
      ),
    );
  }

  Widget _journeyBlock(Journey journey, int depth, int? index) {
    final children = _map.journeys
        .where((j) => j.parent == journey.id)
        .toList();
    final stories = _placementsIn(journey.id);
    final tinted = depth > 0;
    return Container(
      color: tinted ? const Color(0xFFF8FAFC) : Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              18 + depth * 14,
              depth == 0 ? 17 : 12,
              18,
              depth == 0 ? 12 : 7,
            ),
            child: depth == 0
                ? Row(
                    children: [
                      Text(
                        '${(index ?? 0) + 1 < 10 ? '0' : ''}${(index ?? 0) + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          letterSpacing: 0.8,
                          color: StudioColors.subtle,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          journey.label,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: StudioColors.ink,
                          ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(
                        Icons.subdirectory_arrow_right,
                        size: 14,
                        color: StudioColors.subtle,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          journey.label,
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
          ),
          for (final storyId in stories) _storyCell(storyId, depth),
          if (depth == 0 && stories.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 2, 18, 12),
              child: Text(
                '暂无故事',
                style: TextStyle(fontSize: 11, color: StudioColors.subtle),
              ),
            ),
          for (final child in children) _journeyBlock(child, depth + 1, null),
        ],
      ),
    );
  }

  Widget _board() {
    final roots = _roots();
    if (roots.isEmpty) {
      return const Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            '这张地图还没有旅程位置。',
            style: TextStyle(fontSize: 13, color: StudioColors.muted),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < roots.length; i++)
                  Container(
                    width: 300,
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        right: BorderSide(color: Color(0xFFEDF0F5)),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _journeyBlock(roots[i], 0, i),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header() {
    final date = dateOf(_map.updatedAt);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 18, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: StudioColors.line)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '返回',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _map.scope.isEmpty ? '用户故事地图' : _map.scope,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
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
                const SizedBox(height: 4),
                Text(
                  '用户故事地图 · ${_map.journeys.length} 段旅程'
                  '${date.isEmpty ? '' : ' · 更新 $date'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: StudioColors.muted,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 14, 24, 0),
                    child: Text(
                      '横向：用户旅程顺序　纵向：层级与优先级',
                      style: TextStyle(
                        fontSize: 11,
                        color: StudioColors.subtle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 0, 24),
                      child: _board(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
