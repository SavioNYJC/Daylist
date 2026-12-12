import 'package:daylist/transitions/snapshot_fade.dart';
import 'package:material_ui/material_ui.dart';

/// Opens [page] by fading it in around its shared elements (card, title,
/// icon), which fly as Heroes. The page doesn't slide: Heroes aim for where
/// their target sits without the route's slide, so a sliding page made the
/// card land off-target and then jump into place.
Route<T> slideUpRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 450),
    reverseTransitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // Fade evenly over the middle of the transition. An ease-out fade
      // reaches ~80% opacity in the first few frames, which reads as a jolt.
      final fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.15, 0.85, curve: Curves.easeInOut),
      );
      return SnapshotFade(opacity: fade, child: child);
    },
  );
}
