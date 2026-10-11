import 'package:flutter/material.dart';

/// Design tokens — docs/UI_UX.md §2 (matches the web's emerald brand).
abstract final class AppColors {
  static const brand = Color(0xFF009966);
  static const success = Color(0xFF00A63E);
  static const successDark = Color(0xFF05DF72);
  static const warning = Color(0xFFF59E0B);
  static const warningDark = Color(0xFFFBBF24);
  static const info = Color(0xFF2B7FFF);
  static const infoDark = Color(0xFF51A2FF);
  static const danger = Color(0xFFE7000B);
  static const dangerDark = Color(0xFFFF6467);

  /// Web chart palette (--chart-1…5).
  static const chartLight = [Color(0xFFF54900), Color(0xFF009689), Color(0xFF104E64), Color(0xFFFFB900), Color(0xFFFE9A00)];
  static const chartDark = [Color(0xFF1447E6), Color(0xFF00BC7D), Color(0xFFFE9A00), Color(0xFFAD46FF), Color(0xFFFF2056)];
}

/// Semantic colors that adapt to brightness.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({required this.success, required this.warning, required this.info, required this.danger, required this.chart});

  final Color success;
  final Color warning;
  final Color info;
  final Color danger;
  final List<Color> chart;

  static const light = StatusColors(
    success: AppColors.success,
    warning: AppColors.warning,
    info: AppColors.info,
    danger: AppColors.danger,
    chart: AppColors.chartLight,
  );

  static const dark = StatusColors(
    success: AppColors.successDark,
    warning: AppColors.warningDark,
    info: AppColors.infoDark,
    danger: AppColors.dangerDark,
    chart: AppColors.chartDark,
  );

  @override
  StatusColors copyWith({Color? success, Color? warning, Color? info, Color? danger, List<Color>? chart}) => StatusColors(
        success: success ?? this.success,
        warning: warning ?? this.warning,
        info: info ?? this.info,
        danger: danger ?? this.danger,
        chart: chart ?? this.chart,
      );

  @override
  StatusColors lerp(ThemeExtension<StatusColors>? other, double t) {
    if (other is! StatusColors) return this;
    return StatusColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      chart: t < 0.5 ? chart : other.chart,
    );
  }
}

extension ThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  StatusColors get status => Theme.of(this).extension<StatusColors>() ?? StatusColors.light;
  bool get isWide => MediaQuery.sizeOf(this).width >= 600;
}

abstract final class Insets {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    brightness: brightness,
    surface: isDark ? const Color(0xFF0A0A0A) : Colors.white,
  ).copyWith(primary: isDark ? const Color(0xFF34D399) : AppColors.brand, onPrimary: isDark ? Colors.black : Colors.white);

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: 'Roboto',
    visualDensity: VisualDensity.standard,
    extensions: [isDark ? StatusColors.dark : StatusColors.light],
  );

  final radius8 = BorderRadius.circular(8);
  final radius12 = BorderRadius.circular(12);

  return base.copyWith(
    scaffoldBackgroundColor: isDark ? const Color(0xFF0A0A0A) : const Color(0xFFF7F7F8),
    appBarTheme: AppBarTheme(
      backgroundColor: isDark ? const Color(0xFF0A0A0A) : const Color(0xFFF7F7F8),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: isDark ? const Color(0xFF171717) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius12,
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: isDark ? 0.4 : 0.6)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? const Color(0xFF171717) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius8, borderSide: BorderSide(color: scheme.outlineVariant)),
      enabledBorder: OutlineInputBorder(borderRadius: radius8, borderSide: BorderSide(color: scheme.outlineVariant)),
      focusedBorder: OutlineInputBorder(borderRadius: radius8, borderSide: BorderSide(color: scheme.primary, width: 1.6)),
      errorBorder: OutlineInputBorder(borderRadius: radius8, borderSide: BorderSide(color: scheme.error)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: radius12),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: radius12),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: const CircleBorder(),
    ),
    chipTheme: base.chipTheme.copyWith(shape: RoundedRectangleBorder(borderRadius: radius8)),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      indicatorColor: scheme.primary.withValues(alpha: 0.14),
      backgroundColor: isDark ? const Color(0xFF111111) : Colors.white,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.5), space: 1),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: radius8)),
  );
}

/// Money text style: tabular figures so columns of amounts line up.
TextStyle moneyStyle(TextStyle? base, {FontWeight weight = FontWeight.w600}) =>
    (base ?? const TextStyle()).copyWith(fontWeight: weight, fontFeatures: const [FontFeature.tabularFigures()]);
