import 'package:material_ui/material_ui.dart';

class FloatingListItem extends StatefulWidget {
  const FloatingListItem({
    super.key,
    required this.child,
    required this.floatingChild,
    this.bottomMenu,
    this.onFloatingChanged,
    this.enabled = true,
  });

  final Widget child;
  final Widget? floatingChild;
  final Widget? bottomMenu;
  final ValueChanged<bool>? onFloatingChanged;
  final bool enabled;

  @override
  State<FloatingListItem> createState() => FloatingListItemState();
}

class FloatingListItemState extends State<FloatingListItem> {
  final LayerLink _layerLink = LayerLink();

  OverlayEntry? _overlayEntry;
  bool _isFloatingShown = false;

  @override
  void didUpdateWidget(covariant FloatingListItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final overlayEntry = _overlayEntry;
    if (overlayEntry == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_overlayEntry, overlayEntry)) return;
      overlayEntry.markNeedsBuild();
    });
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;

    if (mounted) {
      setState(() {
        widget.onFloatingChanged!(false);
        _isFloatingShown = false;
      });
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null) return;

    setState(() {
      widget.onFloatingChanged!(true);
      _isFloatingShown = true;
    });

    _overlayEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _removeOverlay,
                behavior: HitTestBehavior.translucent,
                child: SizedBox.expand(),
              ),
            ),

            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.topCenter,
              followerAnchor: Alignment.topCenter,
              offset: const Offset(10, 0),
              child: TweenAnimationBuilder(
                tween: Tween(begin: 0.9, end: 1.0),
                duration: Duration(milliseconds: 180),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) {
                  return Transform.scale(scale: scale, child: child);
                },
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width - 80,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Main floating card
                      Material(
                        color: Colors.transparent,
                        elevation: 12,
                        borderRadius: BorderRadius.circular(28),
                        child: widget.floatingChild,
                      ),

                      // Bottom menu
                      if (widget.bottomMenu != null)
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Material(
                            color: Colors.transparent,
                            elevation: 16,
                            borderRadius: BorderRadius.circular(28),
                            child: widget.bottomMenu,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context, rootOverlay: true).insert(_overlayEntry!);
  }

  @override
  void dispose() {
    _overlayEntry?.remove();
    _overlayEntry = null;

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: GestureDetector(
        onLongPress: widget.enabled ? _showOverlay : null,
        child: Visibility(
          visible: !_isFloatingShown,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: widget.child,
        ),
      ),
    );
  }
}
