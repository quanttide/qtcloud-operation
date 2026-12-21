import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_story.dart';

/// 用户故事表单草稿。
class StoryDraft {
  /// 构造草稿。
  const StoryDraft({
    required this.name,
    required this.label,
    required this.who,
    required this.what,
    required this.why,
    required this.criteria,
    required this.business,
    required this.product,
  });

  /// 故事 slug。
  final String name;

  /// 故事名。
  final String label;

  /// 谁。
  final String who;

  /// 要什么。
  final String what;

  /// 为什么。
  final String why;

  /// 验收条件。
  final List<Criterion> criteria;

  /// 业务标记。
  final String business;

  /// 产品标记。
  final String product;

  /// 三段式对象。
  StoryBody get story => StoryBody(who: who, what: what, why: why);
}

class _CriterionControllers {
  _CriterionControllers({String given = '', String when = '', String then = ''})
    : given = TextEditingController(text: given),
      when = TextEditingController(text: when),
      then = TextEditingController(text: then);

  final TextEditingController given;
  final TextEditingController when;
  final TextEditingController then;

  void dispose() {
    given.dispose();
    when.dispose();
    then.dispose();
  }
}

/// 新建／编辑用户故事表单。
class StoryFormDialog extends StatefulWidget {
  /// 构造表单；[initial] 为空表示新建。
  const StoryFormDialog({super.key, this.initial});

  /// 待编辑的用户故事。
  final PlatformStory? initial;

  @override
  State<StoryFormDialog> createState() => _StoryFormDialogState();
}

class _StoryFormDialogState extends State<StoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _label;
  late final TextEditingController _who;
  late final TextEditingController _what;
  late final TextEditingController _why;
  late final TextEditingController _business;
  late final TextEditingController _product;
  final List<_CriterionControllers> _criteria = [];

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _label = TextEditingController(text: initial?.label ?? '');
    _who = TextEditingController(text: initial?.body.who ?? '');
    _what = TextEditingController(text: initial?.body.what ?? '');
    _why = TextEditingController(text: initial?.body.why ?? '');
    _business = TextEditingController(text: initial?.business ?? '');
    _product = TextEditingController(text: initial?.product ?? '');
    for (final criterion in initial?.criteria ?? const <Criterion>[]) {
      _criteria.add(
        _CriterionControllers(
          given: criterion.given,
          when: criterion.when ?? '',
          then: criterion.then,
        ),
      );
    }
    if (_criteria.isEmpty) _criteria.add(_CriterionControllers());
  }

  @override
  void dispose() {
    _name.dispose();
    _label.dispose();
    _who.dispose();
    _what.dispose();
    _why.dispose();
    _business.dispose();
    _product.dispose();
    for (final criterion in _criteria) {
      criterion.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String label) =>
      (value == null || value.trim().isEmpty) ? '$label不能为空' : null;

  void _addCriterion() {
    setState(() => _criteria.add(_CriterionControllers()));
  }

  void _removeCriterion(int index) {
    setState(() {
      _criteria.removeAt(index).dispose();
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final criteria = [
      for (final c in _criteria)
        Criterion(
          given: c.given.text,
          when: c.when.text.trim().isEmpty ? null : c.when.text,
          then: c.then.text,
        ),
    ];
    Navigator.of(context).pop(
      StoryDraft(
        name: _name.text,
        label: _label.text,
        who: _who.text,
        what: _what.text,
        why: _why.text,
        criteria: criteria,
        business: _business.text.trim(),
        product: _product.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '新建用户故事' : '编辑用户故事'),
      content: SizedBox(
        width: 640,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'name（slug）',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _required(value, 'name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _label,
                  decoration: const InputDecoration(
                    labelText: 'label（故事名）',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _required(value, 'label'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _who,
                  decoration: const InputDecoration(
                    labelText: '谁（who）',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _required(value, '谁'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _what,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '要什么（what）',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _required(value, '要什么'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _why,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '为什么（why）',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _required(value, '为什么'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('验收条件', style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _addCriterion,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('添加一条'),
                    ),
                  ],
                ),
                for (var i = 0; i < _criteria.length; i++) ...[
                  Row(
                    children: [
                      Text('第 ${i + 1} 条'),
                      const Spacer(),
                      if (_criteria.length > 1)
                        IconButton(
                          tooltip: '删除这条验收',
                          onPressed: () => _removeCriterion(i),
                          icon: const Icon(Icons.delete_outline),
                        ),
                    ],
                  ),
                  TextFormField(
                    controller: _criteria[i].given,
                    decoration: const InputDecoration(
                      labelText: '给定（given）',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => _required(value, '给定'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _criteria[i].when,
                    decoration: const InputDecoration(
                      labelText: '当（when，可省）',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _criteria[i].then,
                    decoration: const InputDecoration(
                      labelText: '则应（then）',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => _required(value, '则应'),
                  ),
                  const SizedBox(height: 12),
                ],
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
