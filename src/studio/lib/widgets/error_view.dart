import 'package:flutter/material.dart';

/// 取数失败时的提示与重试入口。
class ErrorView extends StatelessWidget {
  /// 构造错误视图。
  const ErrorView({super.key, required this.message, required this.onRetry});

  /// 错误信息。
  final String message;

  /// 重试回调。
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onRetry, child: const Text('重试')),
      ],
    );
  }
}
