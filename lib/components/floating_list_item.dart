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

class FloatingListItemState extends State<FloatingListItem>
    with SingleTickerProviderStateMixin {
  static const _overlayFadeDuration = Duration(milliseconds: 220);

  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _overlayController = OverlayPortalController();
  late final AnimationController _fadeController = AnimationController(
    vsync: this,
    duration: _overlayFadeDuration,
    value: 1,
  );

  bool _isFloatingShown = false;
  bool _isFadingOut = false;

  void _removeOverlay() {
    if (!_isFloatingShown) return;

    _fadeController.stop();
    _fadeController.value = 1;
    _overlayController.hide();
    setState(() {
      widget.onFloatingChanged?.call(false);
      _isFloatingShown = false;
      _isFadingOut = false;
    });
  }

  void _showOverlay() {
    if (_isFloatingShown) return;

    setState(() {
      widget.onFloatingChanged?.call(true);
      _isFloatingShown = true;
      _isFadingOut = false;
    });

    _overlayController.show();
    _fadeController.forward(from: 0);
  }

  void fadeOut() {
    if (!_isFloatingShown || _isFadingOut) return;

    setState(() => _isFadingOut = true);
    _fadeController.reverse().whenComplete(() {
      if (mounted) _removeOverlay();
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _overlayController,
      overlayLocation: OverlayChildLocation.rootOverlay,
      overlayChildBuilder: (context) => IgnorePointer(
        ignoring: _isFadingOut,
        child: FadeTransition(
          key: const ValueKey('floating-list-item-overlay-fade'),
          opacity: _fadeController,
          child: Stack(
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
                offset: const Offset(5, 0),
                child: TweenAnimationBuilder(
                  tween: Tween(begin: 0.9, end: 1.0),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) {
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width - 70,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Material(
                          color: Colors.transparent,
                          elevation: 12,
                          borderRadius: BorderRadius.circular(28),
                          child: widget.floatingChild,
                        ),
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
          ),
        ),
      ),
      child: CompositedTransformTarget(
        link: _layerLink,
        child: GestureDetector(
          onLongPress: widget.enabled ? _showOverlay : null,
          child: IgnorePointer(
            ignoring: _isFloatingShown,
            child: AnimatedOpacity(
              opacity: _isFloatingShown ? 0 : 1,
              duration: _overlayFadeDuration,
              curve: Curves.easeOut,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
