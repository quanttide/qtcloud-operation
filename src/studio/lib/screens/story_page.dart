import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_feedback.dart';
import '../models/platform_story.dart';
import '../services/operation_api.dart';
import '../widgets/error_view.dart';
import '../widgets/excerpt.dart';

/// 故事栏：展示 provider `/stories` 的只读列表，详情按 `/relations` 列出来源反馈。
class StoryPage extends StatefulWidget {
  /// 构造故事页。
  const StoryPage({super.key, required this.api});

  /// provider 只读客户端。
  final OperationApi api;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  List<PlatformStory>? _stories;
  Map<String, PlatformFeedback> _feedbacksById = const {};
  List<FeedbackToStory> _relations = const [];
  String _error = '';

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

  List<PlatformFeedback> _supportingFeedbacks(String storyId) {
    final ids = _relations
        .where((r) => r.storyId == storyId)
        .map((r) => r.feedbackId)
        .toSet();
    return [
      for (final feedback in _feedbacksById.values)
        if (ids.contains(feedback.id)) feedback,
    ];
  }

  String _criterionText(int index, Criterion criterion) {
    final when = criterion.when;
    final whenPart = when == null || when.isEmpty ? '' : '当 $when，';
    return '${index + 1}. 给定 ${criterion.given}，$whenPart则应 ${criterion.then}';
  }

  void _open(PlatformStory item) {
    final supporting = _supportingFeedbacks(item.id);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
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
                Text('验收', style: Theme.of(context).textTheme.titleSmall),
                for (var i = 0; i < item.criteria.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_criterionText(i, item.criteria[i])),
                  ),
                const SizedBox(height: 12),
                Text('来源反馈', style: Theme.of(context).textTheme.titleSmall),
                if (supporting.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text('暂无关联反馈。'),
                  )
                else
                  for (final feedback in supporting)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '· ${excerptOf(feedback.content, max: 120)}（${feedback.id}）',
                      ),
                    ),
                const SizedBox(height: 12),
                Text(
                  'ID：${item.id}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if ((item.business ?? '').isNotEmpty)
                  Text(
                    '业务：${item.business}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if ((item.product ?? '').isNotEmpty)
                  Text(
                    '产品：${item.product}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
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
          Text('故事', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('从反馈提炼的用户故事，点开看三段与验收，并列出支撑它的原话。',
              style: theme.textTheme.bodySmall),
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
