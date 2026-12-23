import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

/// Live liquid glass (true) or the frosted card look (false).
///
/// Profiling on a Galaxy A55 showed the GPU, not the app's code, was the
/// bottleneck: the glass shader, its screen copies, blur and shaped clips
/// averaged 23 ms a frame (budget 16 ms) with 124 ms spikes when a page
/// with glass first appeared. The frosted card draws the same tint, rim and
/// shadow with none of that. Flip this to compare.
const bool kUseLiquidGlass = false;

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
    if (!kUseLiquidGlass) return _FrostedCard(style: style, child: child);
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

/// The cheap stand-in for glass: a translucent tint with a light rim, a
/// soft highlight from the top and the style's shadow. No backdrop reads,
/// no shader, and a plain rounded-rectangle clip.
class _FrostedCard extends StatelessWidget {
  const _FrostedCard({required this.style, required this.child});

  final LiquidGlassStyle style;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = style.color.a > 0
        ? style.color
        : isDark
        ? const Color(0x2EFFFFFF)
        : const Color(0x99FFFFFF);
    final radius = BorderRadius.circular(style.shape?.cornerRadius ?? 50);
    final shadow = style.shadow;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.10 : 0.55),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(alpha: isDark ? 0.06 : 0.25),
              tint,
            ),
            tint,
          ],
        ),
        boxShadow: shadow == null
            ? null
            : [
                BoxShadow(
                  color: shadow.color.withValues(alpha: shadow.opacity),
                  blurRadius: shadow.blur,
                  offset: shadow.offset ?? Offset(0, shadow.blur / 2),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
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
    // The glass is near white in light mode, so white content disappears.
    final foreground = Theme.of(context).colorScheme.onSurface;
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
                  data: IconThemeData(color: foreground, size: 20),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: foreground,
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
