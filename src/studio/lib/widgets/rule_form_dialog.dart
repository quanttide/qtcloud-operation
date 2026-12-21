import 'package:flutter/material.dart';

import '../models/quality_rule.dart';

/// 质检规则表单草稿。
class RuleDraft {
  /// 构造草稿。
  const RuleDraft({
    required this.target,
    required this.key,
    required this.title,
    required this.question,
    required this.severity,
  });

  /// 对象层：feedback／story／relation／map。
  final String target;

  /// 规则键。
  final String key;

  /// 规则标题。
  final String title;

  /// 判定问题。
  final String question;

  /// 处置力度：hard／soft。
  final String severity;
}

/// 新建／编辑质检规则表单。
class RuleFormDialog extends StatefulWidget {
  /// 构造表单；[initial] 为空表示新建，[initialTarget] 是新建时预选的对象层。
  const RuleFormDialog({super.key, this.initial, this.initialTarget});

  /// 待编辑的规则。
  final QualityRule? initial;

  /// 新建时预选的对象层。
  final String? initialTarget;

  @override
  State<RuleFormDialog> createState() => _RuleFormDialogState();
}

class _RuleFormDialogState extends State<RuleFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late String _target =
      widget.initial?.target ?? widget.initialTarget ?? 'feedback';
  late String _severity = widget.initial?.severity == 'soft' ? 'soft' : 'hard';
  late final TextEditingController _key = TextEditingController(
    text: widget.initial?.key ?? '',
  );
  late final TextEditingController _title = TextEditingController(
    text: widget.initial?.title ?? '',
  );
  late final TextEditingController _question = TextEditingController(
    text: widget.initial?.question ?? '',
  );

  @override
  void dispose() {
    _key.dispose();
    _title.dispose();
    _question.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      RuleDraft(
        target: _target,
        key: _key.text.trim(),
        title: _title.text.trim(),
        question: _question.text.trim(),
        severity: _severity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '新建质检规则' : '编辑质检规则'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _target,
                  decoration: const InputDecoration(
                    labelText: '对象层',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'feedback', child: Text('反馈')),
                    DropdownMenuItem(value: 'story', child: Text('故事')),
                    DropdownMenuItem(value: 'relation', child: Text('关联')),
                    DropdownMenuItem(value: 'map', child: Text('地图')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _target = value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _key,
                  decoration: const InputDecoration(
                    labelText: '规则键（全局唯一）',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? '规则键不能为空'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(
                    labelText: '标题',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      (value == null || value.trim().isEmpty) ? '标题不能为空' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _question,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: '判定问题',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? '判定问题不能为空'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _severity,
                  decoration: const InputDecoration(
                    labelText: '处置力度',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'hard', child: Text('硬性（hard）')),
                    DropdownMenuItem(value: 'soft', child: Text('软性（soft）')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _severity = value);
                  },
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
