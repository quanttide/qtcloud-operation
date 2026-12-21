import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_feedback.dart';
import '../models/platform_story.dart';
import '../services/operation_api.dart';
import '../theme.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/error_view.dart';
import '../widgets/excerpt.dart';
import '../widgets/story_form_dialog.dart';
import '../widgets/studio_ui.dart';

/// 故事栏：展示 provider `/stories`，支持搜索、新建、查看、编辑、删除，
/// 以及在其详情中维护与反馈的关联（`/relations`）。
class StoryPage extends StatefulWidget {
  /// 构造故事页。
  const StoryPage({super.key, required this.api, this.token});

  /// provider 客户端。
  final OperationApi api;

  /// 访问令牌；写入需要登录。
  final String? token;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryRelation {
  const _StoryRelation({required this.relation, this.feedback});

  final FeedbackToStory relation;
  final PlatformFeedback? feedback;
}

class _StoryPageState extends State<StoryPage> {
  final TextEditingController _search = TextEditingController();
  List<PlatformStory>? _stories;
  Map<String, PlatformFeedback> _feedbacksById = const {};
  List<FeedbackToStory> _relations = const [];
  String _query = '';
  String _business = '';
  String _product = '';
  String _error = '';
  bool _busy = false;

  bool get _loggedIn => (widget.token ?? '').isNotEmpty;

  bool get _hasFilters =>
      _query.trim().isNotEmpty || _business.isNotEmpty || _product.isNotEmpty;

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
      _stories = null;
      _error = '';
    });
    try {
      final results = await Future.wait<Object>([
        widget.api.fetchFeedbacks(),
        widget.api.fetchStories(),
        widget.api.fetchRelations(),
      ]);
      if (!mounted) return;
      final feedbacks = results[0] as List<PlatformFeedback>;
      final stories = results[1] as List<PlatformStory>;
      final relations = results[2] as List<FeedbackToStory>;
      setState(() {
        _feedbacksById = {for (final f in feedbacks) f.id: f};
        _stories = stories;
        _relations = relations;
        if (_business.isNotEmpty &&
            !_businessesOf(stories).contains(_business)) {
          _business = '';
        }
        if (_product.isNotEmpty && !_productsOf(stories).contains(_product)) {
          _product = '';
        }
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

  List<_StoryRelation> _relationsForStory(String storyId) {
    return [
      for (final relation in _relations.where((r) => r.storyId == storyId))
        _StoryRelation(
          relation: relation,
          feedback: _feedbacksById[relation.feedbackId],
        ),
    ];
  }

  Future<void> _create() async {
    final draft = await showDialog<StoryDraft>(
      context: context,
      builder: (context) => const StoryFormDialog(),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.createStory(
        name: draft.name,
        label: draft.label,
        story: draft.story,
        criteria: draft.criteria,
        business: draft.business,
        product: draft.product,
        token: widget.token,
      ),
      '已创建用户故事',
    );
  }

  Future<void> _edit(PlatformStory item) async {
    final draft = await showDialog<StoryDraft>(
      context: context,
      builder: (context) => StoryFormDialog(initial: item),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.updateStory(
        item.id,
        name: draft.name,
        label: draft.label,
        story: draft.story,
        criteria: draft.criteria,
        business: draft.business,
        product: draft.product,
        token: widget.token,
      ),
      '已更新用户故事',
    );
  }

  Future<void> _delete(PlatformStory item) async {
    final ok = await confirmAction(
      context,
      title: '删除用户故事',
      message: '删除后不可恢复；关联记录不会自动删除。确认删除「${item.label}」？',
      confirmLabel: '删除',
    );
    if (!ok || !mounted) return;
    await _mutate(
      () => widget.api.deleteStory(item.id, token: widget.token),
      '已删除用户故事',
    );
  }

  Future<void> _addRelation(PlatformStory item) async {
    if (!_loggedIn) {
      _showMessage('写入需要登录，请先在右上角登录。');
      return;
    }
    final existing = _relationsForStory(
      item.id,
    ).map((e) => e.relation.feedbackId).toSet();
    final candidates = _feedbacksById.values
        .where((f) => !existing.contains(f.id))
        .toList();
    if (candidates.isEmpty) {
      _showMessage('没有可关联的反馈。');
      return;
    }
    final feedbackId = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('为「${item.label}」关联反馈'),
        children: [
          for (final feedback in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(feedback.id),
              child: Text(
                '${excerptOf(feedback.content, max: 60)}（${feedback.id}）',
              ),
            ),
        ],
      ),
    );
    if (feedbackId == null || !mounted) return;
    await _mutate(
      () => widget.api.createRelation(
        feedbackId: feedbackId,
        storyId: item.id,
        token: widget.token,
      ),
      '已建立关联',
    );
  }

  Future<void> _deleteRelation(FeedbackToStory relation) async {
    final ok = await confirmAction(
      context,
      title: '断开关联',
      message: '断开后反馈与故事仍保留。确认断开这条关联？',
      confirmLabel: '断开',
    );
    if (!ok || !mounted) return;
    await _mutate(
      () => widget.api.deleteRelation(relation.id, token: widget.token),
      '已断开关联',
    );
  }

  String _criterionText(int index, Criterion criterion) {
    final when = criterion.when;
    final whenPart = when == null || when.isEmpty ? '' : '当 $when，';
    return '给定 ${criterion.given}，$whenPart则应 ${criterion.then}';
  }

  String _tags(PlatformStory item) => [
    item.business ?? '',
    item.product ?? '',
  ].where((s) => s.isNotEmpty).join(' · ');

  List<PlatformStory> _filtered(List<PlatformStory> items) {
    final q = _query.trim().toLowerCase();
    return items.where((item) {
      if (_business.isNotEmpty && (item.business ?? '') != _business) {
        return false;
      }
      if (_product.isNotEmpty && (item.product ?? '') != _product) {
        return false;
      }
      if (q.isEmpty) return true;
      final haystack = [
        item.label,
        item.name,
        item.body.who,
        item.body.what,
        item.body.why,
        item.id,
        item.business ?? '',
        item.product ?? '',
        for (final c in item.criteria) '${c.given} ${c.when ?? ''} ${c.then}',
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  List<String> _businessesOf(List<PlatformStory> items) =>
      _valuesOf(items.map((item) => item.business));

  List<String> _productsOf(List<PlatformStory> items) {
    final scoped = _business.isEmpty
        ? items
        : items.where((item) => (item.business ?? '') == _business);
    return _valuesOf(scoped.map((item) => item.product));
  }

  List<String> _valuesOf(Iterable<String?> values) {
    final set = <String>{
      for (final value in values)
        if (value != null && value.isNotEmpty) value,
    };
    final list = set.toList()..sort();
    return list;
  }

  void _selectBusiness(String value) {
    setState(() {
      _business = value;
      final stories = _stories;
      if (stories != null &&
          _product.isNotEmpty &&
          !_productsOf(stories).contains(_product)) {
        _product = '';
      }
    });
  }

  void _openFeedback(PlatformFeedback feedback) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final tags = [
          feedback.business ?? '',
          feedback.product ?? '',
        ].where((s) => s.isNotEmpty).join(' · ');
        return StudioDetailDialog(
          icon: Icons.chat_bubble_outline,
          title: '反馈',
          subtitle: tags.isEmpty ? '原话反馈' : '反馈 · $tags',
          sections: [
            StudioDetailSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StudioSectionTitle(title: '原话'),
                  const SizedBox(height: 16),
                  SelectableText(
                    feedback.content.trim().isEmpty
                        ? '（暂无正文）'
                        : feedback.content,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.65,
                      color: Color(0xFF202B3E),
                    ),
                  ),
                ],
              ),
            ),
            StudioDetailSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StudioSectionTitle(title: '记录'),
                  const SizedBox(height: 16),
                  StudioInfoField(
                    label: '建档',
                    value:
                        '${feedback.feedback.createdBy}　${feedback.feedback.createdAt}',
                  ),
                  StudioInfoField(
                    label: '更新',
                    value:
                        '${feedback.feedback.updatedBy}　${feedback.feedback.updatedAt}',
                  ),
                ],
              ),
            ),
          ],
          techMeta:
              '${tags.isEmpty ? '未标记业务 · 未标记产品' : tags}\nID: ${feedback.id}',
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
  }

  Widget _feedbackLinkCard(BuildContext dialogContext, _StoryRelation link) {
    final feedback = link.feedback;
    final date = feedback == null ? '' : dateOf(feedback.feedback.createdAt);
    final source = feedback == null
        ? '原始反馈不存在'
        : '原始反馈${date.isEmpty ? '' : ' · $date'}';
    final small =
        '$source · 反馈 ${link.relation.feedbackId} · 关联 ${link.relation.id}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
      decoration: BoxDecoration(
        color: StudioColors.feedbackBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: StudioColors.feedbackLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF1FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.description_outlined,
              size: 18,
              color: Color(0xFF285FCB),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feedback == null
                      ? '（反馈不存在）'
                      : excerptOf(feedback.content, max: 120),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: StudioColors.ink,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  small,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: StudioColors.subtle,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (feedback != null)
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    _openFeedback(feedback);
                  },
                  child: const Text('查看详情 →'),
                ),
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  _deleteRelation(link.relation);
                },
                child: const Text('断开'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _open(PlatformStory item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final links = _relationsForStory(item.id);
        final tags = _tags(item);
        return StudioDetailDialog(
          icon: Icons.menu_book_outlined,
          title: item.label,
          status: links.isEmpty ? null : '已关联反馈',
          subtitle: tags.isEmpty ? '用户故事' : '用户故事 · $tags',
          sections: [
            StudioDetailSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StudioSectionTitle(title: '故事描述'),
                  const SizedBox(height: 16),
                  StudioInfoField(label: '谁', value: item.body.who),
                  StudioInfoField(label: '做什么', value: item.body.what),
                  StudioInfoField(label: '为什么', value: item.body.why),
                ],
              ),
            ),
            StudioDetailSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StudioSectionTitle(
                    title: '验收标准',
                    badge: '${item.criteria.length} 条',
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < item.criteria.length; i++)
                    StudioCriterionTile(
                      index: i + 1,
                      text: _criterionText(i, item.criteria[i]),
                    ),
                ],
              ),
            ),
            StudioDetailSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const StudioSectionTitle(title: '来源反馈'),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          _addRelation(item);
                        },
                        icon: const Icon(Icons.add_link, size: 16),
                        label: const Text('添加关联'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (links.isEmpty)
                    const Text(
                      '暂无关联反馈。',
                      style: TextStyle(fontSize: 13, color: StudioColors.muted),
                    )
                  else
                    for (final link in links)
                      _feedbackLinkCard(dialogContext, link),
                ],
              ),
            ),
          ],
          techMeta: '${tags.isEmpty ? '未标记业务 · 未标记产品' : tags}\nID: ${item.id}',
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

  Widget _card(PlatformStory item) {
    final links = _relationsForStory(item.id);
    return StudioHoverCard(
      onTap: () => _open(item),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  excerptOf(item.body.what, max: 100),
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
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.assignment_outlined,
                          size: 14,
                          color: Color(0xFF8993A3),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${item.criteria.length} 条验收',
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
          StudioPill(text: links.isEmpty ? '未关联反馈' : '已关联反馈'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 720;
        final stories = _stories;
        final filtered = stories == null ? null : _filtered(stories);
        final countLabel = stories == null
            ? ''
            : _hasFilters
            ? '显示 ${filtered!.length} 条故事'
            : '共 ${stories.length} 条故事';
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
                    title: '故事',
                    description: '从反馈提炼用户故事，串联需求与验收，推动产品迭代。',
                    actionLabel: '新建故事',
                    onAction: _busy ? null : _create,
                  ),
                  const SizedBox(height: 25),
                  _toolbar(compact, stories, countLabel),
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

  Widget _toolbar(
    bool compact,
    List<PlatformStory>? stories,
    String countLabel,
  ) {
    final businesses = stories == null
        ? const <String>[]
        : _businessesOf(stories);
    final products = stories == null ? const <String>[] : _productsOf(stories);
    final businessSelect = StudioFilterSelect(
      label: '业务',
      value: _business,
      options: businesses,
      onChanged: _selectBusiness,
    );
    final productSelect = StudioFilterSelect(
      label: '产品',
      value: _product,
      options: products,
      onChanged: (value) => setState(() => _product = value),
    );
    final search = StudioSearchField(
      controller: _search,
      hint: '搜索故事标题或关键词…',
      onChanged: (value) => setState(() => _query = value),
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          search,
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              businessSelect,
              productSelect,
              StudioCountLabel(text: countLabel),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Flexible(
          child: Align(alignment: Alignment.centerLeft, child: search),
        ),
        const SizedBox(width: 10),
        businessSelect,
        const SizedBox(width: 8),
        productSelect,
        const Spacer(),
        StudioCountLabel(text: countLabel),
      ],
    );
  }

  Widget _buildBody() {
    if (_error.isNotEmpty) {
      return ErrorView(message: _error, onRetry: _load);
    }
    final stories = _stories;
    if (stories == null) {
      return const Text('加载中…');
    }
    final visible = _filtered(stories);
    if (visible.isEmpty) {
      return StudioEmptyState(message: _hasFilters ? '没有找到匹配的故事' : '还没有故事。');
    }
    return StudioCardGrid(
      itemCount: visible.length,
      itemBuilder: (context, index) => _card(visible[index]),
    );
  }
}
