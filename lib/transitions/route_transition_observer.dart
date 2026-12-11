import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// True while any route (page, sheet or dialog) is animating in or out.
///
/// Glass lenses read the whole screen behind them on every frame; during a
/// transition everything repaints, so they go flat until it settles.
final ValueNotifier<bool> routeTransitionActive = ValueNotifier(false);

/// Feeds [routeTransitionActive]. Registered on the app's navigator.
class RouteTransitionObserver extends NavigatorObserver {
  final Set<Route<dynamic>> _animating = {};
  bool _userGesture = false;

  void _update() =>
      routeTransitionActive.value = _userGesture || _animating.isNotEmpty;

  void _track(Route<dynamic>? route) {
    if (route is! TransitionRoute) return;
    // An open keyboard closing mid-slide resizes both pages every frame;
    // close it as the page change starts instead.
    if (route is PageRoute) FocusManager.instance.primaryFocus?.unfocus();
    final animation = route.animation;
    if (animation == null) return;
    void onStatus(AnimationStatus status) {
      if (status.isAnimating) {
        _animating.add(route);
      } else {
        _animating.remove(route);
        animation.removeStatusListener(onStatus);
      }
      _update();
    }

    animation.addStatusListener(onStatus);
    onStatus(animation.status);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _track(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _track(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _track(newRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _animating.remove(route);
    _update();
  }

  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) {
    _userGesture = true;
    _update();
  }

  @override
  void didStopUserGesture() {
    _userGesture = false;
    _update();
  }
}

/// Completes once no route is animating. Apply freshly loaded data after
/// this, so rebuilding a page doesn't land in the middle of its slide.
Future<void> routeTransitionsSettled() {
  if (!routeTransitionActive.value) return Future.value();
  final done = Completer<void>();
  void listener() {
    if (routeTransitionActive.value) return;
    routeTransitionActive.removeListener(listener);
    done.complete();
  }

  routeTransitionActive.addListener(listener);
  return done.future;
}

/// [future]'s result, held back until route transitions have settled.
Future<T> afterRouteTransitions<T>(Future<T> future) async {
  final result = await future;
  await routeTransitionsSettled();
  return result;
}
