import 'package:material_ui/material_ui.dart';

/// Opens [page] rising a short way from below while fading in. The shared
/// elements (card, title, icon) fly as Heroes, so the rest of the page only
/// needs to arrive gently around them.
Route<T> slideUpRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 450),
    reverseTransitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final slide = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      // Fade evenly over the middle of the transition. An ease-out fade
      // reaches ~80% opacity in the first few frames, which reads as a jolt.
      final fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.15, 0.85, curve: Curves.easeInOut),
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(slide),
          child: child,
        ),
      );
    },
  );
}
