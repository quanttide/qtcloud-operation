import 'package:flutter/material.dart';

import '../models/quality_rule.dart';
import '../services/operation_api.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/error_view.dart';
import '../widgets/rule_form_dialog.dart';

/// 质检规则页：展示 provider `/rules`，可按对象层过滤，支持新建、查看、编辑、删除。
///
/// 规则是共享标准：读公开，登录即可改删，不按建档人限制。
class RulePage extends StatefulWidget {
  /// 构造质检规则页。
  const RulePage({super.key, required this.api, this.token});

  /// provider 客户端。
  final OperationApi api;

  /// 访问令牌；写入需要登录。
  final String? token;

  @override
  State<RulePage> createState() => _RulePageState();
}

class _RulePageState extends State<RulePage> {
  List<QualityRule>? _items;
  String _target = '';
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
      final items = await widget.api.fetchRules(
        target: _target.isEmpty ? null : _target,
      );
      if (!mounted) return;
      setState(() => _items = items);
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = '$err');
    }
  }

  Future<void> _mutate(
    Future<void> Function() action,
    String successMessage,
  ) async {
    if (!_loggedIn) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('写入需要登录，请先登录。')));
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(successMessage)));
      await _load();
    } catch (err) {
      if (!mounted) return;
      await showApiError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final draft = await showDialog<RuleDraft>(
      context: context,
      builder: (context) =>
          RuleFormDialog(initialTarget: _target.isEmpty ? null : _target),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.createRule(
        target: draft.target,
        key: draft.key,
        title: draft.title,
        question: draft.question,
        severity: draft.severity,
        token: widget.token,
      ),
      '已创建质检规则',
    );
  }

  Future<void> _edit(QualityRule item) async {
    final draft = await showDialog<RuleDraft>(
      context: context,
      builder: (context) => RuleFormDialog(initial: item),
    );
    if (draft == null || !mounted) return;
    await _mutate(
      () => widget.api.updateRule(
        item.id,
        target: draft.target,
        key: draft.key,
        title: draft.title,
        question: draft.question,
        severity: draft.severity,
        token: widget.token,
      ),
      '已更新质检规则',
    );
  }

  Future<void> _delete(QualityRule item) async {
    final ok = await confirmAction(
      context,
      title: '删除质检规则',
      message: '删除后该规则不再参与质检。确认删除「${item.title}」？',
      confirmLabel: '删除',
    );
    if (!ok || !mounted) return;
    await _mutate(
      () => widget.api.deleteRule(item.id, token: widget.token),
      '已删除质检规则',
    );
  }

  void _open(QualityRule item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: Text(item.title),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '对象层：${QualityRule.targetLabel(item.target)}　'
                    '处置力度：${QualityRule.severityLabel(item.severity)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Text('判定问题', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  SelectableText(item.question),
                  const SizedBox(height: 16),
                  Text('ID：${item.id}', style: theme.textTheme.bodySmall),
                  Text('key：${item.key}', style: theme.textTheme.bodySmall),
                  Text(
                    '建档：${item.createdBy}　${item.createdAt}',
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    '更新：${item.updatedBy}　${item.updatedAt}',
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
    return Scaffold(
      appBar: AppBar(title: const Text('质检规则')),
      body: Padding(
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
                      Text('质检规则', style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        '写入反馈、故事或关联前按这里的规则质检，未通过会列出违规规则与理由。',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _busy ? null : _create,
                  icon: const Icon(Icons.add),
                  label: const Text('新建规则'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('全部'),
                  selected: _target.isEmpty,
                  onSelected: (_) => _selectTarget(''),
                ),
                for (final target in const ['feedback', 'story', 'relation'])
                  ChoiceChip(
                    label: Text(QualityRule.targetLabel(target)),
                    selected: _target == target,
                    onSelected: (_) => _selectTarget(target),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(child: _buildBody(theme)),
          ],
        ),
      ),
    );
  }

  void _selectTarget(String target) {
    if (_target == target) return;
    setState(() => _target = target);
    _load();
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
      return const Text('还没有质检规则。');
    }
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = items[index];
        return Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            onTap: () => _open(item),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Chip(
                        label: Text(QualityRule.targetLabel(item.target)),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        QualityRule.severityLabel(item.severity),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(item.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    item.question,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${item.key} · ${item.id}',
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
