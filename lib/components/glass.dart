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
///
/// Cost when it is live: each lens copies the whole screen behind it every
/// frame, and its blur doubles that. So every lens shares a copy:
/// neighbouring lenses through a [GlassGroup], a lone one through a batch of
/// its own (which still folds the blur into the single pass). A lens on top
/// of another lens stays flat: glass on glass would need its own copies and
/// is barely visible through the tint below.
class GlassLens extends StatelessWidget {
  const GlassLens({
    super.key,
    this.style = const LiquidGlassStyle(),
    this.child,
    this.flat = false,
  });

  final LiquidGlassStyle style;
  final Widget? child;

  /// Always draw the flat tint. For glass laid over other glass (but not
  /// inside it, which is detected automatically).
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final nested =
        flat ||
        context.dependOnInheritedWidgetOfExactType<_InsideGlass>() != null;
    final lens = ValueListenableBuilder<bool>(
      valueListenable: routeTransitionActive,
      builder: (context, transitioning, _) {
        // Also flat under a sheet or dialog: the glass is behind the
        // barrier there, and the keyboard animating in the sheet would
        // otherwise make every lens below re-read the screen each frame.
        final paused =
            nested ||
            transitioning ||
            !(ModalRoute.isCurrentOf(context) ?? true);
        return TweenAnimationBuilder<double>(
          tween: Tween(end: paused ? 0 : 1),
          // Off instantly when a transition starts; fade back in afterwards.
          duration: paused ? Duration.zero : const Duration(milliseconds: 180),
          builder: (context, glass, _) {
            // Untinted glass still reads as a frosted pane; approximate that.
            final tint = style.color.a > 0
                ? style.color
                : _defaultTint(context);
            return LiquidGlassLens(
              style: style,
              opacity: glass,
              // Tint behind the content, not around it, so ink ripples of
              // tiles inside still show.
              child: Stack(
                // Passes the lens's constraints straight to the content,
                // so it sizes exactly as it did without the tint layer.
                fit: StackFit.passthrough,
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: tint.withValues(alpha: tint.a * (1 - glass)),
                    ),
                  ),
                  _InsideGlass(child: child ?? const SizedBox.shrink()),
                ],
              ),
            );
          },
        );
      },
    );
    if (nested || LiquidGlassBatch.backdropIdOf(context) != null) return lens;
    return GlassGroup(child: lens);
  }

  static Color _defaultTint(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0x33FFFFFF)
      : const Color(0x55FFFFFF);
}

/// Lets every [GlassLens] below share one copy of the screen per frame
/// instead of taking one each.
///
/// Only for lenses that sit side by side: a member can't see glass or
/// anything else painted after the first member, so don't put lenses that
/// overlap other painted layers (like an app bar over a list) in one group.
class GlassGroup extends StatelessWidget {
  const GlassGroup({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LiquidGlassBatch(
    // Blur rides inside the shader pass, so the group costs one read.
    mode: LiquidGlassBatchMode.singlePass,
    child: child,
  );
}

class _InsideGlass extends InheritedWidget {
  const _InsideGlass({required super.child});

  @override
  bool updateShouldNotify(_InsideGlass oldWidget) => false;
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
    this.flat = false,
  });

  /// See [GlassLens.flat].
  final bool flat;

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
        flat: flat,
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
