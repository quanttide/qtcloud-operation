import 'package:flutter/material.dart';

/// 工作台配色，取自 UI 视觉稿。
abstract final class StudioColors {
  /// 页面底色。
  static const bg = Color(0xFFF5F7FA);

  /// 卡片与顶栏底色。
  static const surface = Color(0xFFFFFFFF);

  /// 主文字色。
  static const ink = Color(0xFF172033);

  /// 次级文字色。
  static const muted = Color(0xFF687386);

  /// 更浅的辅助文字色。
  static const subtle = Color(0xFF8791A2);

  /// 分隔线。
  static const line = Color(0xFFE5E9F0);

  /// 主色蓝。
  static const blue = Color(0xFF2563EB);

  /// 选中态浅蓝底。
  static const blueSoft = Color(0xFFEDF4FF);

  /// 关联态绿。
  static const green = Color(0xFF15965B);

  /// 关联态浅绿底。
  static const greenSoft = Color(0xFFE9F8F0);

  /// 危险操作红。
  static const red = Color(0xFFDC4545);

  /// 中性标签底。
  static const chipBg = Color(0xFFF2F4F7);

  /// 标签文字色。
  static const chipInk = Color(0xFF647084);

  /// 来源反馈卡片底色。
  static const feedbackBg = Color(0xFFF7F9FC);

  /// 来源反馈卡片描边。
  static const feedbackLine = Color(0xFFE8EDF6);

  /// 序号圆圈浅蓝底。
  static const numberBg = Color(0xFFEAF2FF);

  /// 悬浮描边。
  static const hoverLine = Color(0xFFB8CDF4);

  /// 输入聚焦描边。
  static const focusLine = Color(0xFF8DB4FF);

  /// toast 底色。
  static const toast = Color(0xFF1F2937);
}

/// 工作台主题：浅灰底、白卡片、蓝主色，与视觉稿一致。
ThemeData buildStudioTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: StudioColors.blue).copyWith(
    primary: StudioColors.blue,
    onPrimary: Colors.white,
    surface: StudioColors.surface,
    onSurface: StudioColors.ink,
    error: StudioColors.red,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: StudioColors.bg,
    textTheme: base.textTheme.apply(
      bodyColor: StudioColors.ink,
      displayColor: StudioColors.ink,
    ),
    iconTheme: const IconThemeData(color: StudioColors.muted),
    dividerTheme: const DividerThemeData(
      color: StudioColors.line,
      thickness: 1,
      space: 1,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: StudioColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: StudioColors.line)),
      iconTheme: IconThemeData(color: StudioColors.muted),
      titleTextStyle: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: StudioColors.ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: StudioColors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      labelStyle: const TextStyle(color: StudioColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: StudioColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: StudioColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: StudioColors.focusLine, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: StudioColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF42516A),
        backgroundColor: StudioColors.surface,
        side: const BorderSide(color: Color(0xFFDCE3ED)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: StudioColors.blue,
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: StudioColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titleTextStyle: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: StudioColors.ink,
      ),
      contentTextStyle: const TextStyle(
        fontSize: 14,
        height: 1.65,
        color: Color(0xFF202B3E),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: StudioColors.surface,
      selectedColor: StudioColors.blueSoft,
      side: const BorderSide(color: StudioColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: const TextStyle(fontSize: 12, color: StudioColors.chipInk),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: StudioColors.toast,
      contentTextStyle: const TextStyle(fontSize: 12, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    ),
  );
}
