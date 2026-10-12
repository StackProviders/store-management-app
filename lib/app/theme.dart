import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'icons.dart';

export 'icons.dart';

/// Design tokens — docs/UI_UX.md §2. A mobile-first take on the brand's
/// emerald: deep emerald gradients for hero surfaces, soft tinted greys for
/// the canvas, white cards, and one accent per meaning.
abstract final class AppColors {
  static const brand = Color(0xFF059669);
  static const brandDeep = Color(0xFF064E3B);
  static const brandDark = Color(0xFF047857);
  static const brandBright = Color(0xFF10B981);
  static const mint = Color(0xFF6EE7B7);
  static const teal = Color(0xFF0D9488);

  static const success = Color(0xFF16A34A);
  static const successDark = Color(0xFF4ADE80);
  static const warning = Color(0xFFF59E0B);
  static const warningDark = Color(0xFFFBBF24);
  static const info = Color(0xFF2563EB);
  static const infoDark = Color(0xFF60A5FA);
  static const danger = Color(0xFFDC2626);
  static const dangerDark = Color(0xFFF87171);
  static const violet = Color(0xFF7C3AED);
  static const violetDark = Color(0xFFA78BFA);

  static const chartLight = [Color(0xFF059669), Color(0xFF2563EB), Color(0xFFF59E0B), Color(0xFF7C3AED), Color(0xFFDC2626)];
  static const chartDark = [Color(0xFF34D399), Color(0xFF60A5FA), Color(0xFFFBBF24), Color(0xFFA78BFA), Color(0xFFF87171)];
}

/// Semantic colors that adapt to brightness.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({required this.success, required this.warning, required this.info, required this.danger, required this.violet, required this.chart});

  final Color success;
  final Color warning;
  final Color info;
  final Color danger;
  final Color violet;
  final List<Color> chart;

  static const light = StatusColors(
    success: AppColors.success,
    warning: AppColors.warning,
    info: AppColors.info,
    danger: AppColors.danger,
    violet: AppColors.violet,
    chart: AppColors.chartLight,
  );

  static const dark = StatusColors(
    success: AppColors.successDark,
    warning: AppColors.warningDark,
    info: AppColors.infoDark,
    danger: AppColors.dangerDark,
    violet: AppColors.violetDark,
    chart: AppColors.chartDark,
  );

  @override
  StatusColors copyWith({Color? success, Color? warning, Color? info, Color? danger, Color? violet, List<Color>? chart}) => StatusColors(
        success: success ?? this.success,
        warning: warning ?? this.warning,
        info: info ?? this.info,
        danger: danger ?? this.danger,
        violet: violet ?? this.violet,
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
      violet: Color.lerp(violet, other.violet, t)!,
      chart: t < 0.5 ? chart : other.chart,
    );
  }
}

/// Surfaces, hairlines and gradients that Material's ColorScheme doesn't name.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.card,
    required this.cardRaised,
    required this.field,
    required this.hairline,
    required this.muted,
    required this.subtle,
    required this.hero,
    required this.heroForeground,
    required this.shadow,
  });

  /// Screen background.
  final Color canvas;

  /// Cards and sheets.
  final Color card;

  /// Elevated pieces on a card (chips, quantity steppers, inner tiles).
  final Color cardRaised;

  /// Text field fill.
  final Color field;

  /// 1px borders and dividers.
  final Color hairline;

  /// Secondary text.
  final Color muted;

  /// Tertiary text, placeholders.
  final Color subtle;

  /// Brand hero surfaces (Home header, totals, success).
  final Gradient hero;
  final Color heroForeground;

  /// Soft, wide shadow for floating pieces (nav bar, FAB, sticky bars).
  final List<BoxShadow> shadow;

  static const light = AppPalette(
    canvas: Color(0xFFF2F5F4),
    card: Colors.white,
    cardRaised: Color(0xFFF4F7F6),
    field: Color(0xFFF0F4F2),
    hairline: Color(0xFFE2E8E5),
    muted: Color(0xFF5E6E68),
    subtle: Color(0xFF94A39D),
    hero: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF065F46), Color(0xFF047857), Color(0xFF0D9488)],
      stops: [0, 0.55, 1],
    ),
    heroForeground: Colors.white,
    shadow: [
      BoxShadow(color: Color(0x14102A22), blurRadius: 24, offset: Offset(0, 8)),
      BoxShadow(color: Color(0x0A102A22), blurRadius: 4, offset: Offset(0, 1)),
    ],
  );

  static const dark = AppPalette(
    canvas: Color(0xFF080C0B),
    card: Color(0xFF111816),
    cardRaised: Color(0xFF19221F),
    field: Color(0xFF161E1B),
    hairline: Color(0xFF223029),
    muted: Color(0xFF9AABA4),
    subtle: Color(0xFF64756E),
    hero: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF053B2E), Color(0xFF065F46), Color(0xFF115E59)],
      stops: [0, 0.6, 1],
    ),
    heroForeground: Colors.white,
    shadow: [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))],
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardRaised: Color.lerp(cardRaised, other.cardRaised, t)!,
      field: Color.lerp(field, other.field, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      hero: t < 0.5 ? hero : other.hero,
      heroForeground: Color.lerp(heroForeground, other.heroForeground, t)!,
      shadow: t < 0.5 ? shadow : other.shadow,
    );
  }
}

extension ThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  StatusColors get status => Theme.of(this).extension<StatusColors>() ?? StatusColors.light;
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
  bool get isWide => MediaQuery.sizeOf(this).width >= 600;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Motion is off when the OS asks for it (docs/UI_UX.md §2 Motion).
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}

abstract final class Insets {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class Radii {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 28.0;
  static const card = BorderRadius.all(Radius.circular(lg));
  static const field = BorderRadius.all(Radius.circular(md));
}

const _fontFamily = 'PlusJakartaSans';
const _fontFallback = ['HindSiliguri'];

TextTheme _textTheme(Color ink, Color muted) {
  TextStyle style(double size, FontWeight weight, {double spacing = 0, double height = 1.3, Color? color}) => TextStyle(
        fontFamily: _fontFamily,
        fontFamilyFallback: _fontFallback,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: spacing,
        height: height,
        color: color ?? ink,
      );
  return TextTheme(
    displayLarge: style(48, FontWeight.w800, spacing: -1.4, height: 1.1),
    displayMedium: style(40, FontWeight.w800, spacing: -1.2, height: 1.1),
    displaySmall: style(34, FontWeight.w800, spacing: -0.9, height: 1.15),
    headlineLarge: style(30, FontWeight.w800, spacing: -0.7, height: 1.2),
    headlineMedium: style(26, FontWeight.w800, spacing: -0.5, height: 1.2),
    headlineSmall: style(22, FontWeight.w700, spacing: -0.3, height: 1.25),
    titleLarge: style(19, FontWeight.w700, spacing: -0.2),
    titleMedium: style(16, FontWeight.w700, spacing: -0.1),
    titleSmall: style(14.5, FontWeight.w700),
    bodyLarge: style(15.5, FontWeight.w500, height: 1.45),
    bodyMedium: style(14, FontWeight.w500, height: 1.45),
    bodySmall: style(12.5, FontWeight.w500, height: 1.4, color: muted),
    labelLarge: style(14.5, FontWeight.w700, spacing: 0.1),
    labelMedium: style(12.5, FontWeight.w600, spacing: 0.1),
    labelSmall: style(11, FontWeight.w700, spacing: 0.3),
  );
}

ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final palette = isDark ? AppPalette.dark : AppPalette.light;
  final ink = isDark ? const Color(0xFFEDF4F1) : const Color(0xFF0E1A16);
  final primary = isDark ? const Color(0xFF34D399) : AppColors.brand;

  final scheme = ColorScheme.fromSeed(seedColor: AppColors.brand, brightness: brightness).copyWith(
    primary: primary,
    onPrimary: isDark ? const Color(0xFF032A20) : Colors.white,
    primaryContainer: isDark ? const Color(0xFF0B3B2E) : const Color(0xFFD1FAE5),
    onPrimaryContainer: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF064E3B),
    secondary: AppColors.teal,
    surface: palette.card,
    onSurface: ink,
    onSurfaceVariant: palette.muted,
    surfaceContainerLowest: palette.card,
    surfaceContainerLow: palette.cardRaised,
    surfaceContainer: palette.field,
    surfaceContainerHigh: palette.cardRaised,
    surfaceContainerHighest: palette.field,
    outline: palette.subtle,
    outlineVariant: palette.hairline,
    error: isDark ? AppColors.dangerDark : AppColors.danger,
    surfaceTint: Colors.transparent,
  );
  final text = _textTheme(ink, palette.muted);

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: _fontFamily,
    fontFamilyFallback: _fontFallback,
    textTheme: text,
    visualDensity: VisualDensity.standard,
    splashFactory: InkSparkle.splashFactory,
    extensions: [isDark ? StatusColors.dark : StatusColors.light, palette],
  );

  const fieldRadius = Radii.field;
  final pill = BorderRadius.circular(Radii.md + 2);

  return base.copyWith(
    scaffoldBackgroundColor: palette.canvas,
    canvasColor: palette.canvas,
    dividerColor: palette.hairline,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.canvas,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: Insets.lg,
      toolbarHeight: 60,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
      iconTheme: IconThemeData(color: ink, size: 22),
      actionsIconTheme: IconThemeData(color: ink, size: 22),
      systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    iconTheme: IconThemeData(color: ink, size: 22),
    // Back / close glyphs from the app's icon set, not Material's.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(AppIcons.arrowBack, size: 22),
      closeButtonIconBuilder: (_) => const Icon(AppIcons.close, size: 20),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: palette.card,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: Radii.card, side: BorderSide(color: palette.hairline.withValues(alpha: isDark ? 0.9 : 0.7))),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 2),
      minVerticalPadding: 10,
      horizontalTitleGap: 14,
      iconColor: palette.muted,
      titleTextStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      subtitleTextStyle: text.bodySmall,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      // White on the tinted canvas (fields sit directly on screens and on cards).
      filled: true,
      fillColor: palette.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: text.bodyMedium?.copyWith(color: palette.subtle, fontWeight: FontWeight.w500),
      labelStyle: text.bodyMedium?.copyWith(color: palette.muted),
      floatingLabelStyle: text.labelLarge?.copyWith(color: primary),
      prefixIconColor: palette.muted,
      suffixIconColor: palette.muted,
      border: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: palette.hairline)),
      enabledBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: palette.hairline)),
      focusedBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: primary, width: 1.6)),
      errorBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: scheme.error, width: 1.2)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: scheme.error, width: 1.6)),
      disabledBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: palette.hairline.withValues(alpha: 0.5))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: RoundedRectangleBorder(borderRadius: pill),
        textStyle: text.labelLarge?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700),
        elevation: 0,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: RoundedRectangleBorder(borderRadius: pill),
        elevation: 0,
        backgroundColor: palette.cardRaised,
        foregroundColor: ink,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: RoundedRectangleBorder(borderRadius: pill),
        side: BorderSide(color: palette.hairline, width: 1.2),
        foregroundColor: ink,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: text.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm + 2)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md))),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: scheme.onPrimary,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
      extendedTextStyle: text.labelLarge,
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm + 2)),
      side: BorderSide(color: palette.hairline),
      backgroundColor: palette.card,
      selectedColor: scheme.primaryContainer,
      labelStyle: text.labelMedium,
      secondaryLabelStyle: text.labelMedium?.copyWith(color: scheme.onPrimaryContainer),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      selectedIcon: const Icon(AppIcons.check, size: 16),
      style: SegmentedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        side: BorderSide(color: palette.hairline),
        selectedBackgroundColor: scheme.primaryContainer,
        selectedForegroundColor: scheme.onPrimaryContainer,
        textStyle: text.labelMedium,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      indicatorColor: scheme.primaryContainer,
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelSmall?.copyWith(
          color: states.contains(WidgetState.selected) ? primary : palette.muted,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: palette.card,
      indicatorColor: scheme.primaryContainer,
      selectedIconTheme: IconThemeData(color: primary),
      unselectedIconTheme: IconThemeData(color: palette.muted),
      selectedLabelTextStyle: text.labelSmall?.copyWith(color: primary, fontWeight: FontWeight.w800),
      unselectedLabelTextStyle: text.labelSmall?.copyWith(color: palette.muted),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      showDragHandle: true,
      backgroundColor: palette.card,
      modalBackgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: palette.hairline,
      dragHandleSize: const Size(44, 5),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl))),
      clipBehavior: Clip.antiAlias,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium?.copyWith(color: palette.muted),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: palette.card,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg), side: BorderSide(color: palette.hairline)),
      textStyle: text.bodyMedium,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(palette.card),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg))),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
      headerBackgroundColor: isDark ? const Color(0xFF065F46) : AppColors.brandDark,
      headerForegroundColor: Colors.white,
      rangeSelectionBackgroundColor: scheme.primaryContainer,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
    ),
    dividerTheme: DividerThemeData(color: palette.hairline, space: 1, thickness: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : palette.subtle),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? primary : palette.field),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? primary : palette.hairline),
    ),
    checkboxTheme: CheckboxThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: primary, linearTrackColor: palette.field, circularTrackColor: Colors.transparent),
    tabBarTheme: TabBarThemeData(
      labelColor: ink,
      unselectedLabelColor: palette.muted,
      labelStyle: text.labelLarge,
      unselectedLabelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: Colors.transparent,
      indicator: UnderlineTabIndicator(borderSide: BorderSide(color: primary, width: 3), borderRadius: BorderRadius.circular(3)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: isDark ? const Color(0xFF2A3833) : const Color(0xFF13201C), borderRadius: BorderRadius.circular(Radii.sm)),
      textStyle: text.labelMedium?.copyWith(color: Colors.white),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: isDark ? const Color(0xFF1F2B27) : const Color(0xFF13201C),
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
      actionTextColor: AppColors.mint,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
      insetPadding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: isDark ? AppColors.dangerDark : AppColors.danger,
      textStyle: text.labelSmall?.copyWith(color: Colors.white),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      shape: const RoundedRectangleBorder(side: BorderSide.none),
      collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
      iconColor: palette.muted,
      collapsedIconColor: palette.muted,
    ),
  );
}

/// Money text style: tabular figures so columns of amounts line up.
TextStyle moneyStyle(TextStyle? base, {FontWeight weight = FontWeight.w700}) =>
    (base ?? const TextStyle()).copyWith(fontWeight: weight, fontFeatures: const [FontFeature.tabularFigures()], letterSpacing: -0.2);
