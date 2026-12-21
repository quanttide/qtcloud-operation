import 'package:flutter/material.dart';

import '../models/platform_feedback.dart';
import '../services/operation_api.dart';
import '../widgets/error_view.dart';
import '../widgets/excerpt.dart';

/// 反馈栏：展示 provider `/feedbacks` 的只读列表。
class FeedbackPage extends StatefulWidget {
  /// 构造反馈页。
  const FeedbackPage({super.key, required this.api});

  /// provider 只读客户端。
  final OperationApi api;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  List<PlatformFeedback>? _items;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _items = null;
      _error = '';
    });
    try {
      final items = await widget.api.fetchFeedbacks();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = '$err');
    }
  }

  void _open(PlatformFeedback item) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('反馈'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SelectableText(
                  item.content.trim().isEmpty ? '（暂无正文）' : item.content,
                ),
                const SizedBox(height: 16),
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
                Text(
                  '建档：${item.feedback.createdBy}　${item.feedback.createdAt}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  '更新：${item.feedback.updatedBy}　${item.feedback.updatedAt}',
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
          Text('反馈', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('原话一字不改，卡片展示摘要，点开看全文。', style: theme.textTheme.bodySmall),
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
    final items = _items;
    if (items == null) {
      return const Text('加载中…');
    }
    if (items.isEmpty) {
      return const Text('还没有反馈。');
    }
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = items[index];
        final excerpt = excerptOf(item.content);
        return Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: () => _open(item),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(excerpt.isEmpty ? '（空）' : excerpt),
                  const SizedBox(height: 8),
                  Text(item.id, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
