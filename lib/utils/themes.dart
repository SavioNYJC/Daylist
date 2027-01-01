import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

ThemeData createAppTheme(Brightness brightness, {Color? seedColor}) {
  final isDark = brightness == Brightness.dark;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: seedColor ?? const Color(0xFF8476A7),
      brightness: brightness,
    ),
    fontFamily: 'DM Sans',
    scaffoldBackgroundColor: isDark ? const Color(0xFF121218) : Colors.white,
    // No spreading ripple on taps anywhere (tiles, buttons, cards); the
    // brief soft highlight while pressed is kept as tap feedback.
    splashFactory: NoSplash.splashFactory,
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(
          color: isDark ? const Color(0xFFBBA9E1) : Colors.grey.shade500,
        ),
      ),
    ),
  );
  final textTheme = base.textTheme;

  return base.copyWith(
    textTheme: textTheme.copyWith(
      headlineLarge: textTheme.headlineLarge?.copyWith(
        fontSize: AppFontSize.display,
        fontWeight: FontWeight.bold,
        letterSpacing: -1,
      ),
      headlineMedium: textTheme.headlineMedium?.copyWith(
        fontSize: AppFontSize.headline,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.5,
      ),
      headlineSmall: textTheme.headlineSmall?.copyWith(
        fontSize: AppFontSize.subheadline,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.5,
      ),
      displayMedium: textTheme.displayMedium?.copyWith(
        fontSize: AppFontSize.subheadline,
      ),
      displaySmall: textTheme.displaySmall?.copyWith(
        fontSize: AppFontSize.large,
      ),
      titleLarge: textTheme.titleLarge?.copyWith(
        fontSize: AppFontSize.title,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: textTheme.titleMedium?.copyWith(
        fontSize: AppFontSize.large,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
      ),
      titleSmall: textTheme.titleSmall?.copyWith(
        fontSize: AppFontSize.body,
        fontWeight: FontWeight.w600,
      ),
      // List tile titles use bodyLarge and subtitles bodyMedium, so these
      // must step down: 18 > 16 > 14.
      bodyLarge: textTheme.bodyLarge?.copyWith(fontSize: AppFontSize.large),
      bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: AppFontSize.body),
      bodySmall: textTheme.bodySmall?.copyWith(fontSize: AppFontSize.small),
      labelLarge: textTheme.labelLarge?.copyWith(
        fontSize: AppFontSize.body,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: textTheme.labelMedium?.copyWith(
        fontSize: AppFontSize.small,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: textTheme.labelSmall?.copyWith(fontSize: AppFontSize.small),
    ),
  );
}

/// The app's only font sizes. Use these (or the theme's text styles,
/// which are built from them) instead of raw numbers. All scale with the
/// device's text-size setting; 14 is the smallest so text stays readable.
abstract final class AppFontSize {
  static const double small = 14;
  static const double body = 16;
  static const double large = 18;
  static const double title = 22;
  static const double subheadline = 24;
  static const double headline = 28;
  static const double display = 40;
}

final appTheme = createAppTheme(Brightness.light);
final darkAppTheme = createAppTheme(Brightness.dark);

const daylistPastelBlue = Color(0xFFD1DBFA);
const daylistDarkBlue = Color(0xFF404B6C);

List<Color> authGradientColors(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const [Color(0xFF090B13), Color(0xFF171D2C), Color(0xFF242338)]
    : const [Color(0xFF0E162F), daylistDarkBlue, daylistPastelBlue];

// Liquid glass themes
var glassCardStyle = LiquidGlassStyle(
  shape: LiquidGlassShape.continuousRoundedRectangle(cornerRadius: 28),
  refractionIndex: 6,
  refractionWidth: 28,
  blur: 2,
  shadow: LiquidGlassShadow(
    blur: 10,
    opacity: 0.25,
    inset: -10,
    cornerRadius: 20,
    offset: Offset(0, 5),
  ),
  // color: Color(0x22FFFFFF),
);

var opaqueCardStyle = glassCardStyle.copyWith(
  blur: 2,
  refractionIndex: 1,
  refractionWidth: 32,
  color: Color(0xCCFFFFFF),
);

LiquidGlassStyle opaqueCardStyleFor(BuildContext context) =>
    opaqueCardStyle.copyWith(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xBB202027)
          : const Color(0xCCFFFFFF),
    );

LiquidGlassStyle glassCardStyleFor(BuildContext context) =>
    glassCardStyle.copyWith(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xBB202027)
          : const Color(0xCCFFFFFF),
    );

var glassButtonStyle = LiquidGlassStyle(
  shape: LiquidGlassShape.continuousRoundedRectangle(cornerRadius: 28),
  refractionIndex: 4,
  refractionWidth: 24,
  blur: 3,
  shadow: LiquidGlassShadow(
    blur: 10,
    opacity: 0.16,
    inset: -15,
    cornerRadius: 20,
    offset: Offset(0, 5),
  ),
  specular: LiquidGlassLight.specular(
    thickness: 2,
    sharpness: 0.8,
    intensity: 1,
    spread: 1.0,
    angle: 39,
  ),
  glow: const LiquidGlassLight.glow(
    thickness: 4,
    intensity: 0.5,
    spread: 0.4,
    angle: 129,
  ),
  // color: Color(0x22FFFFFF),
);
