import 'package:flutter/material.dart';

import '../models/quality_rule.dart';
import '../services/operation_api.dart';
import '../theme.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/error_view.dart';
import '../widgets/rule_form_dialog.dart';
import '../widgets/studio_ui.dart';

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
        return StudioDetailDialog(
          icon: Icons.fact_check_outlined,
          title: item.title,
          subtitle: '质检规则 · ${QualityRule.targetLabel(item.target)}',
          sections: [
            StudioDetailSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StudioSectionTitle(title: '判定问题'),
                  const SizedBox(height: 16),
                  SelectableText(
                    item.question,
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
                  const StudioSectionTitle(title: '规则信息'),
                  const SizedBox(height: 16),
                  StudioInfoField(
                    label: '对象层',
                    value: QualityRule.targetLabel(item.target),
                  ),
                  StudioInfoField(
                    label: '处置力度',
                    value: QualityRule.severityLabel(item.severity),
                  ),
                  StudioInfoField(label: '规则键', value: item.key),
                  StudioInfoField(
                    label: '建档',
                    value: '${item.createdBy}　${item.createdAt}',
                  ),
                  StudioInfoField(
                    label: '更新',
                    value: '${item.updatedBy}　${item.updatedAt}',
                  ),
                ],
              ),
            ),
          ],
          techMeta: 'key: ${item.key}\nID: ${item.id}',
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

  Widget _targetChip(String value, String label) {
    final selected = _target == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => _selectTarget(value),
      selectedColor: StudioColors.blueSoft,
      backgroundColor: StudioColors.surface,
      side: BorderSide(
        color: selected ? StudioColors.focusLine : StudioColors.line,
      ),
      labelStyle: TextStyle(
        fontSize: 12,
        color: selected ? StudioColors.blue : StudioColors.chipInk,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  void _selectTarget(String target) {
    if (_target == target) return;
    setState(() => _target = target);
    _load();
  }

  Widget _card(QualityRule item) {
    return StudioHoverCard(
      onTap: () => _open(item),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StudioPill(
                  text: QualityRule.targetLabel(item.target),
                  tone: StudioPillTone.blue,
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: StudioColors.muted,
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  '${item.key} · ${item.id}',
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.2,
                    color: Color(0xFF8993A3),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          StudioPill(text: QualityRule.severityLabel(item.severity)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('质检规则')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 720;
          final items = _items;
          final countLabel = items == null ? '' : '共 ${items.length} 条规则';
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
                      title: '质检规则',
                      description: '写入反馈、故事、关联或地图前按这里的规则质检，未通过会列出违规规则与理由。',
                      actionLabel: '新建规则',
                      onAction: _busy ? null : _create,
                    ),
                    const SizedBox(height: 25),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _targetChip('', '全部'),
                              _targetChip('feedback', '反馈'),
                              _targetChip('story', '故事'),
                              _targetChip('relation', '关联'),
                              _targetChip('map', '地图'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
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
      ),
    );
  }

  Widget _buildBody() {
    if (_error.isNotEmpty) {
      return ErrorView(message: _error, onRetry: _load);
    }
    final items = _items;
    if (items == null) {
      return const Text('加载中…');
    }
    if (items.isEmpty) {
      return const StudioEmptyState(message: '还没有质检规则。');
    }
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _card(items[index]),
    );
  }
}
