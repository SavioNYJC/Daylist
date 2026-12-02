import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

ThemeData _createAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF8476A7),
      brightness: brightness,
    ),
    fontFamily: 'DM Sans',
    scaffoldBackgroundColor: isDark ? const Color(0xFF121218) : Colors.white,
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
        fontSize: 40,
        fontWeight: FontWeight.bold,
        letterSpacing: -1,
      ),
      headlineMedium: textTheme.headlineMedium?.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.5,
      ),
      headlineSmall: textTheme.headlineSmall?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.5,
      ),
      bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 18),
      bodySmall: textTheme.bodySmall?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w400,
      ),
      labelMedium: textTheme.labelMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
      ),
      displayMedium: textTheme.displayMedium?.copyWith(fontSize: 24),
    ),
  );
}

final appTheme = _createAppTheme(Brightness.light);
final darkAppTheme = _createAppTheme(Brightness.dark);

const daylistPastelBlue = Color(0xFFD1DBFA);
const daylistDarkBlue = Color(0xFF404B6C);

List<Color> authGradientColors(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const [Color(0xFF090B13), Color(0xFF171D2C), Color(0xFF242338)]
    : const [Color(0xFF0E162F), daylistDarkBlue, daylistPastelBlue];

// Liquid glass themes
var glassCardStyle = LiquidGlassStyle(
  shape: LiquidGlassShape.continuousRoundedRectangle(cornerRadius: 28),
  refractionIndex: 2.5,
  refractionWidth: 32,
  blur: 3,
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
          ? const Color(0xEE202027)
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
    thickness: 4,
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
