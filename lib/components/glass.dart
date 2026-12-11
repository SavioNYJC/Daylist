import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

/// [LiquidGlassLens] that turns into a flat tinted card while a route is
/// animating, then fades the glass back in.
///
/// A live lens re-reads the screen behind it on every frame. That's fine
/// when the screen is still, but during a page/sheet transition every lens
/// on both pages does a full-screen pass per frame, which is what made
/// transitions stutter. At opacity 0 the lens skips that pass entirely,
/// and the widget tree never changes, so children (heroes, ink) keep state.
class GlassLens extends StatelessWidget {
  const GlassLens({
    super.key,
    this.style = const LiquidGlassStyle(),
    this.child,
  });

  final LiquidGlassStyle style;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: routeTransitionActive,
      builder: (context, paused, _) => TweenAnimationBuilder<double>(
        tween: Tween(end: paused ? 0 : 1),
        // Off instantly when a transition starts; fade back in afterwards.
        duration: paused ? Duration.zero : const Duration(milliseconds: 180),
        builder: (context, glass, _) {
          // Untinted glass still reads as a frosted pane; approximate that.
          final tint = style.color.a > 0 ? style.color : _defaultTint(context);
          return LiquidGlassLens(
            style: style,
            opacity: glass,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tint.withValues(alpha: tint.a * (1 - glass)),
              ),
              child: child,
            ),
          );
        },
      ),
    );
  }

  static Color _defaultTint(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0x33FFFFFF)
      : const Color(0x55FFFFFF);
}

/// [LiquidGlassButton] built on [GlassLens], so it also goes flat during
/// route transitions. Same look: a pill unless [style] gives a shape.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.width,
    this.height = 48,
    this.style,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final double? width;
  final double height;
  final LiquidGlassStyle? style;

  @override
  Widget build(BuildContext context) {
    final resolved = LiquidGlassButton.defaultStyle.merge(style);
    final shape =
        resolved.shape ??
        LiquidGlassShape.roundedRectangle(cornerRadius: height / 2);
    return SizedBox(
      width: width,
      height: height,
      child: GlassLens(
        style: resolved.copyWith(shape: shape),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(shape.cornerRadius),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Center(
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.white, size: 20),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
