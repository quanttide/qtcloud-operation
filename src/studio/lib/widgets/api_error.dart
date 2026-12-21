import 'package:flutter/material.dart';

import '../models/quality_rule.dart';
import '../services/operation_api.dart';

/// 展示写入失败：质检拦截时列出违规规则与理由，其余情况用 SnackBar。
Future<void> showApiError(BuildContext context, Object error) async {
  if (error is OperationApiException && error.violations.isNotEmpty) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('未通过质检'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('本次内容未写入。按下面的理由修正后再保存。'),
                const SizedBox(height: 12),
                for (final violation in error.violations)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ViolationLine(violation: violation),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
    return;
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
}

class _ViolationLine extends StatelessWidget {
  const _ViolationLine({required this.violation});

  final QualityViolation violation;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '${violation.rule}：',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          TextSpan(text: violation.reason),
        ],
      ),
    );
  }
}
