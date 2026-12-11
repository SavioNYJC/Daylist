import 'package:daylist/components/app_icon.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// What a swipe in one direction does: how its background looks and,
/// optionally, a question to ask before it goes through.
class SwipeAction {
  const SwipeAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onSwiped,
    this.confirm,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onSwiped;

  /// Asked once the swipe is released past the threshold. Returning false
  /// springs the tile back.
  final Future<bool> Function()? confirm;
}

/// Swipe-to-act list row, like Gmail.
///
/// Follows Apple's convention of keeping the destructive action on the
/// trailing edge: [left] (swiping right to left) is where delete goes.
/// As the row is dragged the action's icon grows, and it pops with a
/// haptic tick once letting go would trigger it.
class SwipeActionTile extends StatefulWidget {
  const SwipeActionTile({
    required super.key,
    this.right,
    this.left,
    required this.child,
  });

  /// Swiping right (left edge to right edge).
  final SwipeAction? right;

  /// Swiping left (right edge to left edge).
  final SwipeAction? left;
  final Widget child;

  @override
  State<SwipeActionTile> createState() => _SwipeActionTileState();
}

class _SwipeActionTileState extends State<SwipeActionTile> {
  final _drag = ValueNotifier<DismissUpdateDetails?>(null);

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  SwipeAction? _actionFor(DismissDirection direction) =>
      direction == DismissDirection.startToEnd ? widget.right : widget.left;

  @override
  Widget build(BuildContext context) {
    final right = widget.right;
    final left = widget.left;
    if (right == null && left == null) return widget.child;

    final direction = right != null && left != null
        ? DismissDirection.horizontal
        : right != null
        ? DismissDirection.startToEnd
        : DismissDirection.endToStart;
    return Dismissible(
      key: ValueKey(widget.key),
      direction: direction,
      dismissThresholds: const {
        DismissDirection.startToEnd: 0.35,
        DismissDirection.endToStart: 0.35,
      },
      onUpdate: (details) {
        if (details.reached && !(_drag.value?.reached ?? false)) {
          HapticFeedback.selectionClick();
        }
        _drag.value = details;
      },
      confirmDismiss: (direction) async =>
          await _actionFor(direction)?.confirm?.call() ?? true,
      onDismissed: (direction) => _actionFor(direction)?.onSwiped(),
      // The icon sits on the side the row uncovers, so it shows as soon as
      // the swipe starts: right-swipe actions on the left, left on the right.
      background: right != null
          ? _background(right, Alignment.centerLeft)
          : _background(left!, Alignment.centerRight),
      secondaryBackground: right != null && left != null
          ? _background(left, Alignment.centerRight)
          : null,
      child: widget.child,
    );
  }

  Widget _background(SwipeAction action, Alignment alignment) {
    return ValueListenableBuilder<DismissUpdateDetails?>(
      valueListenable: _drag,
      builder: (context, drag, _) {
        final reached = drag?.reached ?? false;
        // 0 at rest, 1 at the point where letting go triggers the action.
        final progress = ((drag?.progress ?? 0) / 0.35).clamp(0.0, 1.0);
        final onColor = Colors.white;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          alignment: alignment,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: action.color.withValues(alpha: reached ? 1 : 0.8),
          ),
          child: AnimatedScale(
            // Full size from the first pixel; pops once letting go acts.
            scale: reached ? 1.15 : 0.9 + 0.1 * progress,
            duration: const Duration(milliseconds: 180),
            curve: reached ? Curves.easeOutBack : Curves.easeOut,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(action.icon, color: onColor, size: 26),
                const SizedBox(width: 8),
                Text(
                  action.label,
                  style: TextStyle(color: onColor, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Grows and fades a row in when it first builds with [animate] set, e.g.
/// a row brought back by Undo. Otherwise shows it as-is.
class AppearTransition extends StatefulWidget {
  const AppearTransition({
    super.key,
    required this.animate,
    required this.child,
  });

  final bool animate;
  final Widget child;

  @override
  State<AppearTransition> createState() => _AppearTransitionState();
}

class _AppearTransitionState extends State<AppearTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: widget.animate ? 0 : 1,
  )..forward();

  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _curve,
      alignment: Alignment.topCenter,
      child: FadeTransition(opacity: _curve, child: widget.child),
    );
  }
}

/// Asks before a playlist is deleted. Deleting removes its events too.
Future<bool> confirmPlaylistDelete(BuildContext context) async {
  final colors = Theme.of(context).colorScheme;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      icon: AppIcon(Icons.delete_outline, color: colors.error, size: 28),
      title: const Text('Delete this playlist?'),
      content: const Text(
        'The playlist and its events will be deleted. You can undo this '
        'for a few seconds afterwards.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
