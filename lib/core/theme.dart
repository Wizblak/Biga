import 'package:material_ui/material_ui.dart';

/// Biga design tokens, sampled from Biga 1.2.0 on a real phone (dark), plus
/// a warm light palette. Colors switch with [BigaColors.use]; the app root
/// calls it before building the theme, so read them during build only.
abstract final class BigaColors {
  static Brightness _brightness = Brightness.dark;
  static Brightness get brightness => _brightness;
  static bool get isLight => _brightness == Brightness.light;

  static const amoled = Color(0xFF000000);

  static Color background = const Color(0xFF0C0C0E);
  static Color surface = const Color(0xFF19181D);
  static Color surfaceRaised = const Color(0xFF232124);
  static Color track = const Color(0xFF2B292C);
  static Color divider = const Color(0xFF1C1B1F);
  static Color text = const Color(0xFFF4EDE5);
  static Color textMuted = const Color(0xFFA8A4A1);
  static Color textFaint = const Color(0xFF6E6A67);

  /// Signature accent: soft rose (deeper in light mode for contrast).
  static Color rose = const Color(0xFFDE9F98);
  static Color playButton = const Color(0xFFF4EDE3);
  static Color onPlayButton = const Color(0xFF0C0C0E);
  static Color danger = const Color(0xFFE5776B);

  /// Placeholder artwork gradient (warm gold to charcoal), same in both modes.
  static const goldLight = Color(0xFFA18764);
  static const goldMid = Color(0xFF6E5B43);
  static const goldDark = Color(0xFF1D1E20);

  static void use(Brightness b) {
    _brightness = b;
    if (b == Brightness.light) {
      background = const Color(0xFFF6F1EA);
      surface = const Color(0xFFFFFCF8);
      surfaceRaised = const Color(0xFFFFFFFF);
      track = const Color(0xFFE4DCD2);
      divider = const Color(0xFFEAE2D8);
      text = const Color(0xFF1B1A1C);
      textMuted = const Color(0xFF6A645F);
      textFaint = const Color(0xFF9D968F);
      rose = const Color(0xFFB0605A);
      playButton = const Color(0xFF1B1A1C);
      onPlayButton = const Color(0xFFF6F1EA);
      danger = const Color(0xFFC2483C);
    } else {
      background = const Color(0xFF0C0C0E);
      surface = const Color(0xFF19181D);
      surfaceRaised = const Color(0xFF232124);
      track = const Color(0xFF2B292C);
      divider = const Color(0xFF1C1B1F);
      text = const Color(0xFFF4EDE5);
      textMuted = const Color(0xFFA8A4A1);
      textFaint = const Color(0xFF6E6A67);
      rose = const Color(0xFFDE9F98);
      playButton = const Color(0xFFF4EDE3);
      onPlayButton = const Color(0xFF0C0C0E);
      danger = const Color(0xFFE5776B);
    }
  }

  /// Makes an accent readable on the current background: light and soft on
  /// dark, deeper on light.
  static Color readableAccent(Color c, Brightness b) {
    if (b == Brightness.dark) return c;
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness(hsl.lightness.clamp(0.30, 0.46)).toColor();
  }
}

/// Text drawn over artwork or photos, which stay dark in both themes.
const kOnImage = Color(0xFFF4EDE5);

abstract final class BigaRadii {
  static const chip = 28.0;
  static const card = 28.0;
  static const art = 36.0;
  static const tile = 16.0;
  static const sheet = 32.0;
}

abstract final class BigaSpace {
  static const gutter = 24.0;
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 16.0;
  static const l = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

const kFontFamily = 'Manrope';

/// Accent tint used behind an active element (nav pill, pressed chip).
Color accentTint(Color accent, Color bg) => Color.alphaBlend(accent.withValues(alpha: 0.14), bg);

ThemeData buildBigaTheme({
  required Color accent,
  required bool amoled,
  required double textScale,
  Brightness brightness = Brightness.dark,
}) {
  BigaColors.use(brightness);
  final light = brightness == Brightness.light;
  final black = amoled && !light;
  final bg = black ? BigaColors.amoled : BigaColors.background;
  final surface = black ? const Color(0xFF111013) : BigaColors.surface;
  final raised = black ? const Color(0xFF1A191C) : BigaColors.surfaceRaised;

  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
  ).copyWith(
    primary: accent,
    onPrimary: light ? Colors.white : BigaColors.background,
    secondary: accent,
    surface: bg,
    onSurface: BigaColors.text,
    onSurfaceVariant: BigaColors.textMuted,
    surfaceContainerLowest: bg,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: raised,
    surfaceContainerHighest: BigaColors.track,
    outline: BigaColors.track,
    outlineVariant: BigaColors.divider,
    error: BigaColors.danger,
  );

  TextStyle t(double size, FontWeight w, {double ls = 0, double h = 1.25, Color? c}) =>
      TextStyle(
        fontFamily: kFontFamily,
        fontSize: size * textScale,
        fontWeight: w,
        letterSpacing: ls,
        height: h,
        color: c ?? BigaColors.text,
        // Manrope ships as a variable font; drive its weight axis directly.
        fontVariations: [FontVariation.weight(w.value.toDouble())],
      );

  final textTheme = TextTheme(
    displayLarge: t(64, FontWeight.w800, ls: -2.4, h: 1.0),
    displayMedium: t(52, FontWeight.w800, ls: -2.0, h: 1.02),
    displaySmall: t(44, FontWeight.w800, ls: -1.6, h: 1.05),
    headlineLarge: t(36, FontWeight.w800, ls: -1.2, h: 1.1),
    headlineMedium: t(30, FontWeight.w800, ls: -1.0, h: 1.12),
    headlineSmall: t(24, FontWeight.w700, ls: -0.6, h: 1.15),
    titleLarge: t(20, FontWeight.w700, ls: -0.3),
    titleMedium: t(17, FontWeight.w700, ls: -0.2),
    titleSmall: t(15, FontWeight.w600),
    bodyLarge: t(16, FontWeight.w500, c: BigaColors.text),
    bodyMedium: t(14, FontWeight.w500, c: BigaColors.textMuted),
    bodySmall: t(12.5, FontWeight.w500, c: BigaColors.textMuted),
    labelLarge: t(15, FontWeight.w700),
    labelMedium: t(12, FontWeight.w700, ls: 3.2, c: BigaColors.textMuted),
    labelSmall: t(11, FontWeight.w700, ls: 2.6, c: BigaColors.textMuted),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: kFontFamily,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    highlightColor: Colors.transparent,
    iconTheme: IconThemeData(color: BigaColors.text, size: 26),
    dividerTheme: DividerThemeData(color: BigaColors.divider, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: raised,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: BigaColors.textFaint,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(BigaRadii.sheet)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: raised,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: light ? BigaColors.text : raised,
      contentTextStyle: textTheme.bodyLarge!.copyWith(color: light ? BigaColors.background : null),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 3,
      activeTrackColor: BigaColors.text,
      inactiveTrackColor: BigaColors.track,
      thumbColor: BigaColors.text,
      overlayColor: BigaColors.text.withValues(alpha: 0.08),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      trackShape: const RoundedRectSliderTrackShape(),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? (light ? Colors.white : BigaColors.background) : BigaColors.textMuted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent : BigaColors.track),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      hintStyle: textTheme.bodyLarge!.copyWith(color: BigaColors.textFaint),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BigaRadii.chip),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: light ? Colors.white : BigaColors.background,
        minimumSize: const Size(64, 56),
        textStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BigaRadii.chip)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent, textStyle: textTheme.labelLarge),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}
