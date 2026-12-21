import 'dart:math';

import 'package:flutter/material.dart';
import 'package:quanttide_operation/quanttide_operation.dart';

import '../models/platform_story.dart';
import '../models/platform_story_map.dart';

/// 用户故事地图表单草稿。
class MapDraft {
  /// 构造草稿。
  const MapDraft({
    required this.journeys,
    required this.placements,
    required this.business,
    required this.product,
  });

  /// 旅程骨架。
  final List<Journey> journeys;

  /// 故事落点。
  final List<Placement> placements;

  /// 业务标记。
  final String business;

  /// 产品标记。
  final String product;
}

class _JourneyRow {
  _JourneyRow({required this.id, String label = '', this.parent})
    : label = TextEditingController(text: label);

  final String id;
  final TextEditingController label;
  String? parent;

  void dispose() => label.dispose();
}

class _PlacementRow {
  _PlacementRow({this.storyId, this.journeyId});

  String? storyId;
  String? journeyId;
}

/// 生成 v4 UUID；地图与旅程位置 id 用。
String generateUuid() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}

/// 新建／编辑用户故事地图表单。
class MapFormDialog extends StatefulWidget {
  /// 构造表单；[initial] 为空表示新建。
  const MapFormDialog({super.key, this.initial, required this.stories});

  /// 待编辑的地图。
  final PlatformStoryMap? initial;

  /// 可落点的已建档故事。
  final List<PlatformStory> stories;

  @override
  State<MapFormDialog> createState() => _MapFormDialogState();
}

class _MapFormDialogState extends State<MapFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _business;
  late final TextEditingController _product;
  final List<_JourneyRow> _journeys = [];
  final List<_PlacementRow> _placements = [];
  String _error = '';

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _business = TextEditingController(text: initial?.business ?? '');
    _product = TextEditingController(text: initial?.product ?? '');
    final journeys = initial?.journeys ?? const <Journey>[];
    for (final journey in journeys) {
      _journeys.add(
        _JourneyRow(
          id: journey.id,
          label: journey.label,
          parent: journey.parent,
        ),
      );
    }
    if (_journeys.isEmpty) {
      _journeys.add(_JourneyRow(id: generateUuid()));
    }
    for (final placement in initial?.placements ?? const <Placement>[]) {
      _placements.add(
        _PlacementRow(
          storyId: placement.storyId,
          journeyId: placement.journeyId,
        ),
      );
    }
  }

  @override
  void dispose() {
    _business.dispose();
    _product.dispose();
    for (final journey in _journeys) {
      journey.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String label) =>
      (value == null || value.trim().isEmpty) ? '$label不能为空' : null;

  void _addJourney() {
    setState(() => _journeys.add(_JourneyRow(id: generateUuid())));
  }

  void _moveJourney(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _journeys.length) return;
    setState(() {
      final row = _journeys.removeAt(index);
      _journeys.insert(target, row);
    });
  }

  void _removeJourney(int index) {
    setState(() {
      final removed = _journeys.removeAt(index);
      removed.dispose();
      for (final journey in _journeys) {
        if (journey.parent == removed.id) journey.parent = null;
      }
      _placements.removeWhere((row) => row.journeyId == removed.id);
    });
  }

  void _addPlacement() {
    setState(() => _placements.add(_PlacementRow()));
  }

  void _removePlacement(int index) {
    setState(() => _placements.removeAt(index));
  }

  /// 同一旅程位置内上移或下移，跨位置的落点不参与交换。
  void _movePlacement(int index, int delta) {
    final row = _placements[index];
    var target = index + delta;
    while (target >= 0 && target < _placements.length) {
      if (_placements[target].journeyId == row.journeyId) {
        setState(() {
          final other = _placements[target];
          _placements[target] = row;
          _placements[index] = other;
        });
        return;
      }
      target += delta;
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_journeys.isEmpty) {
      setState(() => _error = '至少保留一个旅程位置。');
      return;
    }
    final seen = <String>{};
    for (final row in _placements) {
      if (row.storyId == null || row.journeyId == null) {
        setState(() => _error = '每个落点都要选故事与旅程位置。');
        return;
      }
      if (!seen.add(row.storyId!)) {
        setState(() => _error = '同一故事只能落在一个旅程位置。');
        return;
      }
    }
    Navigator.of(context).pop(
      MapDraft(
        journeys: [
          for (final journey in _journeys)
            Journey(
              id: journey.id,
              label: journey.label.text.trim(),
              parent: journey.parent,
            ),
        ],
        placements: [
          for (final row in _placements)
            Placement(storyId: row.storyId!, journeyId: row.journeyId!),
        ],
        business: _business.text.trim(),
        product: _product.text.trim(),
      ),
    );
  }

  Widget _select({
    required String label,
    required String? value,
    required List<DropdownMenuItem<String?>> items,
    required ValueChanged<String?> onChanged,
    String? hint,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          hint: hint == null ? null : Text(hint),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  List<DropdownMenuItem<String?>> _journeyItems(_JourneyRow current) {
    return [
      const DropdownMenuItem<String?>(value: null, child: Text('顶层')),
      for (final other in _journeys.where((row) => row.id != current.id))
        DropdownMenuItem<String?>(
          value: other.id,
          child: Text(
            other.label.text.trim().isEmpty ? '未命名位置' : other.label.text,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];
  }

  List<DropdownMenuItem<String?>> _storyItems(String? current) {
    final ids = <String>{for (final story in widget.stories) story.id};
    return [
      for (final story in widget.stories)
        DropdownMenuItem<String?>(
          value: story.id,
          child: Text(story.label, overflow: TextOverflow.ellipsis),
        ),
      if (current != null && !ids.contains(current))
        DropdownMenuItem<String?>(value: current, child: const Text('（故事不存在）')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '新建地图' : '编辑地图'),
      content: SizedBox(
        width: 720,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text('旅程位置', style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _addJourney,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('添加旅程'),
                    ),
                  ],
                ),
                for (var i = 0; i < _journeys.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _journeys[i].label,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: '位置名',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) => _required(value, '位置名'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 190,
                        child: _select(
                          label: '上层位置',
                          value: _journeys[i].parent,
                          items: _journeyItems(_journeys[i]),
                          onChanged: (value) =>
                              setState(() => _journeys[i].parent = value),
                        ),
                      ),
                      IconButton(
                        tooltip: '上移这个旅程位置',
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        onPressed: i == 0 ? null : () => _moveJourney(i, -1),
                        icon: const Icon(Icons.arrow_upward),
                      ),
                      IconButton(
                        tooltip: '下移这个旅程位置',
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        onPressed: i == _journeys.length - 1
                            ? null
                            : () => _moveJourney(i, 1),
                        icon: const Icon(Icons.arrow_downward),
                      ),
                      IconButton(
                        tooltip: '删除这个旅程位置',
                        onPressed: () => _removeJourney(i),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('故事落点', style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _addPlacement,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('添加落点'),
                    ),
                  ],
                ),
                if (_placements.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      '空位置保留在骨架里；有故事后可添加落点。',
                      style: TextStyle(fontSize: 12, color: Color(0xFF687386)),
                    ),
                  ),
                for (var i = 0; i < _placements.length; i++) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: _select(
                          label: '用户故事',
                          value: _placements[i].storyId,
                          hint: '选择故事',
                          items: _storyItems(_placements[i].storyId),
                          onChanged: (value) =>
                              setState(() => _placements[i].storyId = value),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: _select(
                          label: '旅程位置',
                          value: _placements[i].journeyId,
                          hint: '选择位置',
                          items: [
                            for (final journey in _journeys)
                              DropdownMenuItem<String?>(
                                value: journey.id,
                                child: Text(
                                  journey.label.text.trim().isEmpty
                                      ? '未命名位置'
                                      : journey.label.text,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _placements[i].journeyId = value),
                        ),
                      ),
                      IconButton(
                        tooltip: '上移这个落点',
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        onPressed: () => _movePlacement(i, -1),
                        icon: const Icon(Icons.arrow_upward),
                      ),
                      IconButton(
                        tooltip: '下移这个落点',
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        onPressed: () => _movePlacement(i, 1),
                        icon: const Icon(Icons.arrow_downward),
                      ),
                      IconButton(
                        tooltip: '删除这个落点',
                        onPressed: () => _removePlacement(i),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
                TextFormField(
                  controller: _business,
                  decoration: const InputDecoration(
                    labelText: '业务标记',
                    helperText: '一范围一图，业务与产品共同决定图名',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _required(value, '业务标记'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _product,
                  decoration: const InputDecoration(
                    labelText: '产品标记',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _required(value, '产品标记'),
                ),
                if (_error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFDC4545),
                    ),
                  ),
                ],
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
