import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show PaintingContextCallback;
import 'package:material_ui/material_ui.dart';

/// A [FadeTransition] for big subtrees (whole pages).
///
/// A normal fade renders its child into an offscreen layer every frame. On
/// the Galaxy A55's GPU a full-screen layer costs 30-40 ms a frame (traced),
/// so page fades stuttered. While partly faded this instead draws a picture
/// of the child, taken once, with transparency, which costs about as much as
/// drawing one image. The child is live again once fully shown, so use it
/// only where the child is still during the fade (as pages are while their
/// route animates).
class SnapshotFade extends StatefulWidget {
  const SnapshotFade({super.key, required this.opacity, required this.child});

  final Animation<double> opacity;
  final Widget child;

  @override
  State<SnapshotFade> createState() => _SnapshotFadeState();
}

class _SnapshotFadeState extends State<SnapshotFade> {
  final _controller = SnapshotController();
  late final _painter = _FadePainter(widget.opacity);

  @override
  void initState() {
    super.initState();
    widget.opacity.addListener(_sync);
    _sync();
  }

  @override
  void didUpdateWidget(SnapshotFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.opacity == widget.opacity) return;
    oldWidget.opacity.removeListener(_sync);
    widget.opacity.addListener(_sync);
    _painter.opacity = widget.opacity;
    _sync();
  }

  void _sync() {
    final value = widget.opacity.value;
    _controller.allowSnapshotting = value > 0 && value < 1;
  }

  @override
  void dispose() {
    widget.opacity.removeListener(_sync);
    _controller.dispose();
    _painter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    controller: _controller,
    // Falls back to painting live if the page holds a platform view (map).
    mode: SnapshotMode.permissive,
    painter: _painter,
    child: widget.child,
  );
}

class _FadePainter extends SnapshotPainter {
  _FadePainter(this._opacity) {
    _opacity.addListener(notifyListeners);
  }

  Animation<double> _opacity;
  set opacity(Animation<double> value) {
    _opacity.removeListener(notifyListeners);
    _opacity = value..addListener(notifyListeners);
    notifyListeners();
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) {
    // shortcut: no fade when live (only with a platform view mid-fade); it
    // just appears/disappears at the halfway point.
    if (_opacity.value >= 0.5) painter(context, offset);
  }

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    final alpha = _opacity.value;
    if (alpha <= 0) return;
    context.canvas.drawImageRect(
      image,
      Offset.zero & sourceSize,
      offset & (sourceSize / pixelRatio),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, alpha)
        ..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _FadePainter oldPainter) =>
      oldPainter._opacity != _opacity;

  @override
  void dispose() {
    _opacity.removeListener(notifyListeners);
    super.dispose();
  }
}
