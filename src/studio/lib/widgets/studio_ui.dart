import 'package:flutter/material.dart';

import '../theme.dart';

/// 页头：上方小字眉题、大标题、说明与右侧主按钮。
class StudioPageHeader extends StatelessWidget {
  /// 构造页头。
  const StudioPageHeader({
    super.key,
    required this.title,
    required this.description,
    this.actionLabel,
    this.actionIcon = Icons.add,
    this.onAction,
  });

  /// 页面大标题。
  final String title;

  /// 页面说明。
  final String description;

  /// 主按钮文字；为空时不显示按钮。
  final String? actionLabel;

  /// 主按钮图标。
  final IconData actionIcon;

  /// 主按钮回调。
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PRODUCT OPERATIONS',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.3,
                  height: 1.2,
                  color: StudioColors.subtle,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 28,
                  letterSpacing: -1.1,
                  height: 1.15,
                  color: StudioColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(fontSize: 13, color: StudioColors.muted),
              ),
            ],
          ),
        ),
        if (actionLabel != null) ...[
          const SizedBox(width: 20),
          FilledButton.icon(
            onPressed: onAction,
            icon: Icon(actionIcon, size: 18),
            label: Text(actionLabel!),
          ),
        ],
      ],
    );
  }
}

/// 搜索输入框：圆角白底，左侧放大镜。
class StudioSearchField extends StatelessWidget {
  /// 构造搜索框。
  const StudioSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  /// 输入控制器。
  final TextEditingController controller;

  /// 占位提示。
  final String hint;

  /// 输入变化回调。
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: SizedBox(
        height: 42,
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 13, color: StudioColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8B95A5)),
            prefixIcon: const Icon(
              Icons.search,
              size: 18,
              color: Color(0xFF8B95A5),
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 40,
            ),
            contentPadding: const EdgeInsets.only(right: 14),
          ),
        ),
      ),
    );
  }
}

/// 列表计数文字。
class StudioCountLabel extends StatelessWidget {
  /// 构造计数。
  const StudioCountLabel({super.key, required this.text});

  /// 计数文本。
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 12, color: Color(0xFF8993A3)),
    );
  }
}

/// 悬浮卡片：白底圆角描边，悬停时描边变蓝并浮起。
class StudioHoverCard extends StatefulWidget {
  /// 构造卡片。
  const StudioHoverCard({super.key, required this.onTap, required this.child});

  /// 点击回调。
  final VoidCallback onTap;

  /// 卡片内容。
  final Widget child;

  @override
  State<StudioHoverCard> createState() => _StudioHoverCardState();
}

class _StudioHoverCardState extends State<StudioHoverCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: StudioColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _hover ? StudioColors.hoverLine : StudioColors.line,
          ),
          boxShadow: _hover
              ? const [
                  BoxShadow(
                    color: Color(0x141D3559),
                    blurRadius: 18,
                    offset: Offset(0, 5),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            hoverColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 胶囊标签色调。
enum StudioPillTone {
  /// 中性灰。
  neutral,

  /// 主色蓝。
  blue,

  /// 关联绿。
  green,
}

/// 胶囊标签。
class StudioPill extends StatelessWidget {
  /// 构造标签。
  const StudioPill({
    super.key,
    required this.text,
    this.tone = StudioPillTone.neutral,
  });

  /// 标签文字。
  final String text;

  /// 色调。
  final StudioPillTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      StudioPillTone.neutral => (StudioColors.chipBg, StudioColors.chipInk),
      StudioPillTone.blue => (StudioColors.blueSoft, StudioColors.blue),
      StudioPillTone.green => (StudioColors.greenSoft, StudioColors.green),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          height: 1.2,
          color: fg,
          fontWeight: tone == StudioPillTone.neutral
              ? FontWeight.w500
              : FontWeight.w600,
        ),
      ),
    );
  }
}

/// 小节标题：竖条加标题，可带计数徽标。
class StudioSectionTitle extends StatelessWidget {
  /// 构造小节标题。
  const StudioSectionTitle({super.key, required this.title, this.badge});

  /// 标题文字。
  final String title;

  /// 计数徽标文字（如「3 条」）。
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: StudioColors.blue,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: StudioColors.ink,
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: 10),
          StudioPill(text: badge!, tone: StudioPillTone.blue),
        ],
      ],
    );
  }
}

/// 详情弹窗中的分节：上下留白，底部细分隔线。
class StudioDetailSection extends StatelessWidget {
  /// 构造分节。
  const StudioDetailSection({super.key, required this.child});

  /// 分节内容。
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 21),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: StudioColors.line)),
      ),
      child: child,
    );
  }
}

/// 标签与值的两列信息行。
class StudioInfoField extends StatelessWidget {
  /// 构造信息行。
  const StudioInfoField({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 88,
  });

  /// 标签。
  final String label;

  /// 值。
  final String value;

  /// 标签列宽。
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                height: 1.65,
                fontWeight: FontWeight.w600,
                color: StudioColors.muted,
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Text(
              value.trim().isEmpty ? '（空）' : value,
              style: const TextStyle(
                fontSize: 14,
                height: 1.65,
                color: Color(0xFF202B3E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 验收条件的序号条目。
class StudioCriterionTile extends StatelessWidget {
  /// 构造条目。
  const StudioCriterionTile({
    super.key,
    required this.index,
    required this.text,
  });

  /// 序号（从 1 起）。
  final int index;

  /// 条件文字。
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 25,
            height: 25,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: StudioColors.numberBg,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StudioColors.blue,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                height: 1.65,
                color: Color(0xFF202B3E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 空列表占位。
class StudioEmptyState extends StatelessWidget {
  /// 构造空状态。
  const StudioEmptyState({super.key, required this.message});

  /// 提示文字。
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: StudioColors.line),
      ),
      alignment: Alignment.center,
      child: Text(
        message,
        style: const TextStyle(fontSize: 13, color: Color(0xFF8993A3)),
      ),
    );
  }
}

/// 危险操作按钮（删除）。
class StudioDangerButton extends StatelessWidget {
  /// 构造删除按钮。
  const StudioDangerButton({
    super.key,
    required this.onPressed,
    this.label = '删除',
  });

  /// 点击回调。
  final VoidCallback? onPressed;

  /// 按钮文字。
  final String label;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: StudioColors.red,
        side: const BorderSide(color: Color(0xFFF2CACA)),
        backgroundColor: StudioColors.surface,
      ),
      icon: const Icon(Icons.delete_outline, size: 16),
      label: Text(label),
    );
  }
}

/// 详情弹窗：头部图标与标题、分节内容、底部技术信息与操作按钮。
class StudioDetailDialog extends StatelessWidget {
  /// 构造详情弹窗。
  const StudioDetailDialog({
    super.key,
    required this.icon,
    required this.title,
    this.status,
    this.statusTone = StudioPillTone.green,
    required this.subtitle,
    required this.sections,
    this.techMeta,
    required this.actions,
  });

  /// 头部图标。
  final IconData icon;

  /// 标题。
  final String title;

  /// 标题旁的状态标签。
  final String? status;

  /// 状态标签色调。
  final StudioPillTone statusTone;

  /// 标题下方副标题。
  final String subtitle;

  /// 各分节内容。
  final List<Widget> sections;

  /// 底部技术信息（业务／产品与 ID）。
  final String? techMeta;

  /// 底部操作按钮。
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(30, 28, 30, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF3478EF), Color(0xFF1751C6)],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, color: Colors.white, size: 23),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 22,
                                  letterSpacing: -0.8,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                  color: StudioColors.ink,
                                ),
                              ),
                              if (status != null)
                                StudioPill(text: status!, tone: statusTone),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF758096),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: '关闭',
                      icon: const Icon(Icons.close, size: 22),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final section in sections) section,
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    if (techMeta != null && techMeta!.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.hexagon_outlined,
                              size: 18,
                              color: Color(0xFF7B879A),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Flexible(
                            child: Text(
                              techMeta!,
                              style: const TextStyle(
                                fontSize: 11,
                                height: 1.5,
                                color: Color(0xFF778196),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      const SizedBox.shrink(),
                    Wrap(spacing: 9, runSpacing: 9, children: actions),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 分类过滤器：白底下拉，显示「业务：全部」或「业务：qtcloud」等。
class StudioFilterSelect extends StatelessWidget {
  /// 构造过滤器。
  const StudioFilterSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  /// 分类名，如「业务」「产品」。
  final String label;

  /// 当前选中的值；空串表示全部。
  final String value;

  /// 可选值。
  final List<String> options;

  /// 选择变化回调；选「全部」时回传空串。
  final ValueChanged<String> onChanged;

  static const String _all = '__all__';

  @override
  Widget build(BuildContext context) {
    final selected = value.isNotEmpty && options.contains(value) ? value : _all;
    return Container(
      height: 42,
      constraints: const BoxConstraints(minWidth: 118),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StudioColors.line),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected,
          isDense: true,
          borderRadius: BorderRadius.circular(10),
          dropdownColor: Colors.white,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: Color(0xFF8B95A5),
          ),
          style: const TextStyle(fontSize: 13, color: StudioColors.ink),
          selectedItemBuilder: (context) => [
            _labelText('全部'),
            for (final option in options) _labelText(option),
          ],
          items: [
            DropdownMenuItem(value: _all, child: Text('全部$label')),
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (next) => onChanged(next == _all ? '' : (next ?? '')),
        ),
      ),
    );
  }

  Widget _labelText(String text) {
    return Text(
      '$label：$text',
      style: const TextStyle(fontSize: 13, color: StudioColors.ink),
    );
  }
}

/// 卡片列表：窄屏单列，宽屏（≥ 800）两列。
class StudioCardGrid extends StatelessWidget {
  /// 构造卡片列表。
  const StudioCardGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  /// 卡片数量。
  final int itemCount;

  /// 卡片构造器。
  final Widget Function(BuildContext context, int index) itemBuilder;

  /// 两列布局的宽度阈值。
  static const double twoColumnMinWidth = 800;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < twoColumnMinWidth) {
          return ListView.separated(
            itemCount: itemCount,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: itemBuilder,
          );
        }
        const gap = 12.0;
        final left = <Widget>[];
        final right = <Widget>[];
        for (var index = 0; index < itemCount; index++) {
          final card = Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: itemBuilder(context, index),
          );
          (index.isEven ? left : right).add(card);
        }
        return SingleChildScrollView(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: left,
                ),
              ),
              const SizedBox(width: gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: right,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
