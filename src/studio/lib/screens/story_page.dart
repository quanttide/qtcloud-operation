import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_feedback.dart';
import '../models/platform_story.dart';
import '../services/operation_api.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/error_view.dart';
import '../widgets/excerpt.dart';
import '../widgets/story_form_dialog.dart';

/// 故事栏：展示 provider `/stories`，支持新建、查看、编辑、删除，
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
  List<PlatformStory>? _stories;
  Map<String, PlatformFeedback> _feedbacksById = const {};
  List<FeedbackToStory> _relations = const [];
  String _error = '';
  bool _busy = false;

  bool get _loggedIn => (widget.token ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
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
    return '${index + 1}. 给定 ${criterion.given}，$whenPart则应 ${criterion.then}';
  }

  void _open(PlatformStory item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final links = _relationsForStory(item.id);
        return AlertDialog(
          title: Text(item.label),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Field(label: '谁', value: item.body.who),
                  _Field(label: '什么', value: item.body.what),
                  _Field(label: '为什么', value: item.body.why),
                  const SizedBox(height: 12),
                  Text('验收', style: theme.textTheme.titleSmall),
                  for (var i = 0; i < item.criteria.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(_criterionText(i, item.criteria[i])),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text('来源反馈', style: theme.textTheme.titleSmall),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          _addRelation(item);
                        },
                        icon: const Icon(Icons.add_link, size: 18),
                        label: const Text('添加关联'),
                      ),
                    ],
                  ),
                  if (links.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('暂无关联反馈。'),
                    )
                  else
                    for (final link in links)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                link.feedback == null
                                    ? '· （反馈不存在）（反馈 ${link.relation.feedbackId} · 关联 ${link.relation.id}）'
                                    : '· ${excerptOf(link.feedback!.content, max: 120)}（反馈 ${link.relation.feedbackId} · 关联 ${link.relation.id}）',
                              ),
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
                      ),
                  const SizedBox(height: 12),
                  Text('ID：${item.id}', style: theme.textTheme.bodySmall),
                  if ((item.business ?? '').isNotEmpty)
                    Text(
                      '业务：${item.business}',
                      style: theme.textTheme.bodySmall,
                    ),
                  if ((item.product ?? '').isNotEmpty)
                    Text(
                      '产品：${item.product}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _edit(item);
              },
              child: const Text('编辑'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _delete(item);
              },
              child: const Text('删除'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('故事', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      '从反馈提炼的用户故事，点开看三段与验收，并维护与来源反馈的关联。',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : _create,
                icon: const Icon(Icons.add),
                label: const Text('新建故事'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(child: _buildBody(theme)),
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_error.isNotEmpty) {
      return ErrorView(message: _error, onRetry: _load);
    }
    final stories = _stories;
    if (stories == null) {
      return const Text('加载中…');
    }
    if (stories.isEmpty) {
      return const Text('还没有故事。');
    }
    return ListView.separated(
      itemCount: stories.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = stories[index];
        return Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: () => _open(item),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.label, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(excerptOf(item.body.what, max: 100)),
                  const SizedBox(height: 8),
                  Text(
                    '${item.criteria.length} 条验收 · ${item.id}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label：',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
