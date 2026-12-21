import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_story.dart';
import '../models/platform_story_map.dart';
import '../services/operation_api.dart';
import '../theme.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/error_view.dart';
import '../widgets/excerpt.dart';
import '../widgets/map_form_dialog.dart';
import '../widgets/studio_ui.dart';

/// 地图栏：展示 provider `/maps`，按用户旅程与优先级排布已建档故事。
class MapPage extends StatefulWidget {
  /// 构造地图页。
  const MapPage({super.key, required this.api, this.token});

  /// provider 客户端。
  final OperationApi api;

  /// 访问令牌；写入需要登录。
  final String? token;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final TextEditingController _search = TextEditingController();
  List<PlatformStoryMap>? _maps;
  Map<String, PlatformStory> _storiesById = const {};
  String _query = '';
  String _error = '';
  bool _busy = false;

  bool get _loggedIn => (widget.token ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _maps = null;
      _error = '';
    });
    try {
      final results = await Future.wait<Object>([
        widget.api.fetchMaps(),
        widget.api.fetchStories(),
      ]);
      if (!mounted) return;
      final maps = results[0] as List<PlatformStoryMap>;
      final stories = results[1] as List<PlatformStory>;
      setState(() {
        _maps = maps;
        _storiesById = {for (final story in stories) story.id: story};
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = '$err');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _mutate(
    Future<void> Function() action,
    String successMessage,
  ) async {
    if (!_loggedIn) {
      _showMessage('写入需要登录，请先在右上角登录。');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      _showMessage(successMessage);
      await _load();
    } catch (err) {
      if (mounted) await showApiError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final draft = await showDialog<MapDraft>(
      context: context,
      builder: (context) =>
          MapFormDialog(stories: _storiesById.values.toList()),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.createMap(
        journeys: draft.journeys,
        placements: draft.placements,
        business: draft.business,
        product: draft.product,
        token: widget.token,
      ),
      '已创建地图',
    );
  }

  Future<void> _edit(PlatformStoryMap item) async {
    final draft = await showDialog<MapDraft>(
      context: context,
      builder: (context) =>
          MapFormDialog(initial: item, stories: _storiesById.values.toList()),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.updateMap(
        item.id,
        journeys: draft.journeys,
        placements: draft.placements,
        business: draft.business,
        product: draft.product,
        token: widget.token,
      ),
      '已更新地图',
    );
  }

  Future<void> _delete(PlatformStoryMap item) async {
    final ok = await confirmAction(
      context,
      title: '删除地图',
      message: '删除后不可恢复；故事本身不会删除。确认删除这张地图？',
      confirmLabel: '删除',
    );
    if (!ok || !mounted) return;
    await _mutate(
      () => widget.api.deleteMap(item.id, token: widget.token),
      '已删除地图',
    );
  }

  List<PlatformStoryMap> _filtered(List<PlatformStoryMap> items) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((item) {
      final haystack = [
        item.scope,
        item.id,
        for (final journey in item.journeys) journey.label,
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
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

  Widget _boardStoryCard(String storyId) {
    final story = _storiesById[storyId];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: StudioColors.line),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: story == null ? null : () => _openStory(story),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              story?.label ?? '（故事不存在）',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: story == null ? StudioColors.subtle : StudioColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _board(PlatformStoryMap item) {
    final journeys = item.journeys;
    if (journeys.isEmpty) {
      return const Text(
        '这张地图还没有旅程位置。',
        style: TextStyle(fontSize: 13, color: StudioColors.muted),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final journey in journeys)
            Container(
              width: 220,
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StudioColors.feedbackBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: StudioColors.feedbackLine),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    journey.parent == null
                        ? journey.label
                        : '↳ ${journey.label}',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      fontWeight: journey.parent == null
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: journey.parent == null
                          ? StudioColors.ink
                          : StudioColors.muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._placementsIn(
                    item,
                    journey.id,
                  ).map((storyId) => _boardStoryCard(storyId)),
                  if (_placementsIn(item, journey.id).isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Text(
                        '暂无故事',
                        style: TextStyle(
                          fontSize: 11,
                          color: StudioColors.subtle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<String> _placementsIn(PlatformStoryMap item, String journeyId) {
    return [
      for (final placement in item.placements)
        if (placement.journeyId == journeyId) placement.storyId,
    ];
  }

  void _open(PlatformStoryMap item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final date = dateOf(item.updatedAt);
        return StudioDetailDialog(
          icon: Icons.map_outlined,
          title: item.scope.isEmpty ? '用户故事地图' : item.scope,
          status: '${item.placements.length} 条故事',
          statusTone: StudioPillTone.blue,
          subtitle:
              '${item.journeys.length} 段旅程'
              '${date.isEmpty ? '' : ' · 更新 $date'}',
          sections: [StudioDetailSection(child: _board(item))],
          techMeta:
              '${item.scope.isEmpty ? '未标记业务 · 未标记产品' : item.scope}\n'
              'ID: ${item.id}',
          actions: [
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _edit(item);
              },
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('编辑'),
            ),
            StudioDangerButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _delete(item);
              },
            ),
          ],
        );
      },
    );
  }

  Widget _card(PlatformStoryMap item) {
    final date = dateOf(item.updatedAt);
    return StudioHoverCard(
      onTap: () => _open(item),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.scope.isEmpty ? '未标记范围' : item.scope,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${item.journeys.length} 段旅程 · ${item.placements.length} 条故事',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: StudioColors.muted,
                  ),
                ),
                const SizedBox(height: 11),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (date.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.schedule_outlined,
                            size: 14,
                            color: Color(0xFF8993A3),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '更新 $date',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF8993A3),
                            ),
                          ),
                        ],
                      ),
                    Text(
                      item.id,
                      style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 0.2,
                        color: Color(0xFF8993A3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          StudioPill(
            text: item.placements.isEmpty
                ? '空图'
                : '${item.placements.length} 条故事',
            tone: item.placements.isEmpty
                ? StudioPillTone.neutral
                : StudioPillTone.blue,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 720;
        final maps = _maps;
        final filtered = maps == null ? null : _filtered(maps);
        final countLabel = maps == null
            ? ''
            : _query.trim().isEmpty
            ? '共 ${maps.length} 张地图'
            : '显示 ${filtered!.length} 张地图';
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 15 : 40,
                compact ? 25 : 34,
                compact ? 15 : 40,
                16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StudioPageHeader(
                    title: '地图',
                    description: '已建档故事按用户旅程排成二维图，读产品全貌。',
                    actionLabel: '新建地图',
                    onAction: _busy ? null : _create,
                  ),
                  const SizedBox(height: 25),
                  Row(
                    children: [
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: StudioSearchField(
                            controller: _search,
                            hint: '搜索范围或旅程位置…',
                            onChanged: (value) =>
                                setState(() => _query = value),
                          ),
                        ),
                      ),
                      const Spacer(),
                      StudioCountLabel(text: countLabel),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(child: _buildBody()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody() {
    if (_error.isNotEmpty) {
      return ErrorView(message: _error, onRetry: _load);
    }
    final maps = _maps;
    if (maps == null) {
      return const Text('加载中…');
    }
    final visible = _filtered(maps);
    if (visible.isEmpty) {
      return StudioEmptyState(
        message: _query.trim().isEmpty ? '还没有地图。' : '没有找到匹配的地图',
      );
    }
    return StudioCardGrid(
      itemCount: visible.length,
      itemBuilder: (context, index) => _card(visible[index]),
    );
  }
}
