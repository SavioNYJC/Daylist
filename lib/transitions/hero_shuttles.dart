import 'dart:ui' show lerpDouble;

import 'package:daylist/components/app_icon.dart';
import 'package:material_ui/material_ui.dart';

// Hero flights between a playlist row and the event detail page.
// Flutter passes these builders the detail page's route animation, which
// runs 0 (list) -> 1 (detail) in both directions, so one builder serves the
// push and the pop. Set the same builder on both Heroes of a pair.

/// The detail page's card colour, so flights can land on it exactly.
Color detailCardColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xEE202027)
    : const Color(0xCCFFFFFF);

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

/// Blends the card from its list colour and corners into the detail card.
HeroFlightShuttleBuilder cardHeroShuttle({
  required Color listColor,
  required Color detailColor,
}) {
  return (flightContext, animation, direction, fromContext, toContext) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Color.lerp(listColor, detailColor, t),
            borderRadius: BorderRadius.circular(lerpDouble(20, 28, t)!),
          ),
        );
      },
    );
  };
}
