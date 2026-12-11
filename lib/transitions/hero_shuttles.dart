import 'package:daylist/components/app_icon.dart';
import 'package:material_ui/material_ui.dart';

// Hero flights between a playlist row and the event detail page.
// Flutter passes these builders the detail page's route animation, which
// runs 0 (list) -> 1 (detail) in both directions, so one builder serves the
// push and the pop. Set the same builder on both Heroes of a pair.

/// Heroes fly in a straight line. MaterialApp's default arcs the path,
/// which makes a growing card swing sideways before it lands.
RectTween linearRectTween(Rect? begin, Rect? end) =>
    RectTween(begin: begin, end: end);

/// Flies the detail page's version (icon or title) and scales it to the
/// flight's box, so it grows and shrinks smoothly instead of re-laying out
/// at each size. Falls back to the list's version when the detail side is
/// not plain content (e.g. a text field while editing).
HeroFlightShuttleBuilder scalingHeroShuttle({
  Alignment alignment = Alignment.center,
}) {
  return (flightContext, animation, direction, fromContext, toContext) {
    final from = (fromContext.widget as Hero).child;
    final to = (toContext.widget as Hero).child;
    final detail = direction == HeroFlightDirection.push ? to : from;
    final list = direction == HeroFlightDirection.push ? from : to;
    final shown = detail is Text || detail is AppIcon ? detail : list;
    // Material gives the text a style context; without it the overlay
    // draws it with the debug underline.
    return Material(
      type: MaterialType.transparency,
      child: FittedBox(alignment: alignment, child: shown),
    );
  };
}

/// Cross-fades the list card into the detail card while the flight grows
/// it, drawing each side's real card. The flight then ends on exactly the
/// widget it hands over to, so nothing pops in when it lands.
HeroFlightShuttleBuilder cardHeroShuttle() {
  return (flightContext, animation, direction, fromContext, toContext) {
    final from = (fromContext.widget as Hero).child;
    final to = (toContext.widget as Hero).child;
    final detail = direction == HeroFlightDirection.push ? to : from;
    final list = direction == HeroFlightDirection.push ? from : to;
    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(opacity: ReverseAnimation(animation), child: list),
        FadeTransition(opacity: animation, child: detail),
      ],
    );
  };
}
