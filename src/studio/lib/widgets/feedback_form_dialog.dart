import 'package:flutter/material.dart';

import '../models/platform_feedback.dart';

/// 反馈表单草稿。
class FeedbackDraft {
  /// 构造草稿。
  const FeedbackDraft({
    required this.content,
    required this.business,
    required this.product,
  });

  /// 原话。
  final String content;

  /// 业务标记（可为空）。
  final String business;

  /// 产品标记（可为空）。
  final String product;
}

/// 新建／编辑反馈表单。
class FeedbackFormDialog extends StatefulWidget {
  /// 构造表单；[initial] 为空表示新建。
  const FeedbackFormDialog({super.key, this.initial});

  /// 待编辑的反馈。
  final PlatformFeedback? initial;

  @override
  State<FeedbackFormDialog> createState() => _FeedbackFormDialogState();
}

class _FeedbackFormDialogState extends State<FeedbackFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _content = TextEditingController(
    text: widget.initial?.content ?? '',
  );
  late final TextEditingController _business = TextEditingController(
    text: widget.initial?.business ?? '',
  );
  late final TextEditingController _product = TextEditingController(
    text: widget.initial?.product ?? '',
  );

  @override
  void dispose() {
    _content.dispose();
    _business.dispose();
    _product.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      FeedbackDraft(
        content: _content.text,
        business: _business.text.trim(),
        product: _product.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '新建反馈' : '编辑反馈'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _content,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: '原话',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      (value == null || value.trim().isEmpty) ? '原话不能为空' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _business,
                  decoration: const InputDecoration(
                    labelText: '业务标记（可选）',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _product,
                  decoration: const InputDecoration(
                    labelText: '产品标记（可选）',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('保存')),
      ],
    );
  }
}
