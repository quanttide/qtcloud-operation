import 'package:flutter/material.dart';

import '../models/platform_feedback.dart';
import '../services/operation_api.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/error_view.dart';
import '../widgets/excerpt.dart';
import '../widgets/feedback_form_dialog.dart';

/// 反馈栏：展示 provider `/feedbacks`，支持新建、查看、编辑、删除。
class FeedbackPage extends StatefulWidget {
  /// 构造反馈页。
  const FeedbackPage({super.key, required this.api, this.token});

  /// provider 客户端。
  final OperationApi api;

  /// 访问令牌；写入需要登录。
  final String? token;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  List<PlatformFeedback>? _items;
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
    final draft = await showDialog<FeedbackDraft>(
      context: context,
      builder: (context) => const FeedbackFormDialog(),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.createFeedback(
        content: draft.content,
        business: draft.business,
        product: draft.product,
        token: widget.token,
      ),
      '已创建反馈',
    );
  }

  Future<void> _edit(PlatformFeedback item) async {
    final draft = await showDialog<FeedbackDraft>(
      context: context,
      builder: (context) => FeedbackFormDialog(initial: item),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.updateFeedback(
        item.id,
        content: draft.content,
        business: draft.business,
        product: draft.product,
        token: widget.token,
      ),
      '已更新反馈',
    );
  }

  Future<void> _delete(PlatformFeedback item) async {
    final ok = await confirmAction(
      context,
      title: '删除反馈',
      message: '删除后不可恢复，原话将移除。确认删除这条反馈？',
      confirmLabel: '删除',
    );
    if (!ok || !mounted) return;
    await _mutate(
      () => widget.api.deleteFeedback(item.id, token: widget.token),
      '已删除反馈',
    );
  }

  void _open(PlatformFeedback item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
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
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                if ((item.business ?? '').isNotEmpty)
                  Text(
                    '业务：${item.business}',
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                if ((item.product ?? '').isNotEmpty)
                  Text(
                    '产品：${item.product}',
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                Text(
                  '建档：${item.feedback.createdBy}　${item.feedback.createdAt}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                Text(
                  '更新：${item.feedback.updatedBy}　${item.feedback.updatedAt}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('反馈', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      '原话一字不改，卡片展示摘要，点开看全文。',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : _create,
                icon: const Icon(Icons.add),
                label: const Text('新建反馈'),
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
