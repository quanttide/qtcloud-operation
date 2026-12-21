import 'package:flutter/material.dart';

import '../models/platform_feedback.dart';
import '../services/operation_api.dart';
import '../theme.dart';
import '../widgets/api_error.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/error_view.dart';
import '../widgets/excerpt.dart';
import '../widgets/feedback_form_dialog.dart';
import '../widgets/studio_ui.dart';

/// 反馈栏：展示 provider `/feedbacks`，支持搜索、新建、查看、编辑、删除。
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
  final TextEditingController _search = TextEditingController();
  List<PlatformFeedback>? _items;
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
      _items = null;
      _error = '';
    });
    try {
      final items = await widget.api.fetchFeedbacks();
      if (!mounted) return;
      setState(() {
        _items = items;
        if (_business.isNotEmpty && !_businessesOf(items).contains(_business)) {
          _business = '';
        }
        if (_product.isNotEmpty && !_productsOf(items).contains(_product)) {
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

  List<PlatformFeedback> _filtered(List<PlatformFeedback> items) {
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
        item.content,
        item.id,
        item.business ?? '',
        item.product ?? '',
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  List<String> _businessesOf(List<PlatformFeedback> items) =>
      _valuesOf(items.map((item) => item.business));

  List<String> _productsOf(List<PlatformFeedback> items) {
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
      final items = _items;
      if (items != null &&
          _product.isNotEmpty &&
          !_productsOf(items).contains(_product)) {
        _product = '';
      }
    });
  }

  String _tagsOf(PlatformFeedback item) => [
    item.business ?? '',
    item.product ?? '',
  ].where((s) => s.isNotEmpty).join(' · ');

  void _open(PlatformFeedback item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final tags = _tagsOf(item);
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
                    item.content.trim().isEmpty ? '（暂无正文）' : item.content,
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
                        '${item.feedback.createdBy}　${item.feedback.createdAt}',
                  ),
                  StudioInfoField(
                    label: '更新',
                    value:
                        '${item.feedback.updatedBy}　${item.feedback.updatedAt}',
                  ),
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

  Widget _card(PlatformFeedback item) {
    final excerpt = excerptOf(item.content);
    final tags = _tagsOf(item);
    final date = dateOf(item.feedback.createdAt);
    return StudioHoverCard(
      onTap: () => _open(item),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  excerpt.isEmpty ? '（空）' : excerpt,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.ink,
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
                            Icons.description_outlined,
                            size: 14,
                            color: Color(0xFF8993A3),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '建档 $date',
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
          if (tags.isNotEmpty) ...[
            const SizedBox(width: 18),
            StudioPill(text: tags),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 720;
        final items = _items;
        final filtered = items == null ? null : _filtered(items);
        final countLabel = items == null
            ? ''
            : _hasFilters
            ? '显示 ${filtered!.length} 条反馈'
            : '共 ${items.length} 条反馈';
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
                    title: '反馈',
                    description: '原话一字不改，卡片展示摘要，点开看全文。',
                    actionLabel: '新建反馈',
                    onAction: _busy ? null : _create,
                  ),
                  const SizedBox(height: 25),
                  _toolbar(compact, items, countLabel),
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
    List<PlatformFeedback>? items,
    String countLabel,
  ) {
    final businesses = items == null ? const <String>[] : _businessesOf(items);
    final products = items == null ? const <String>[] : _productsOf(items);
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
      hint: '搜索反馈内容或关键词…',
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
    final items = _items;
    if (items == null) {
      return const Text('加载中…');
    }
    final visible = _filtered(items);
    if (visible.isEmpty) {
      return StudioEmptyState(message: _hasFilters ? '没有找到匹配的反馈' : '还没有反馈。');
    }
    return StudioCardGrid(
      itemCount: visible.length,
      itemBuilder: (context, index) => _card(visible[index]),
    );
  }
}
