import 'package:daylist/components/app_icon.dart';
import 'package:material_ui/material_ui.dart';

/// An event's icon that becomes a check mark when the event is completed.
/// Completing pops the check in with a ring burst; [onTap] toggles it.
class EventCompletionIcon extends StatefulWidget {
  const EventCompletionIcon({
    super.key,
    required this.icon,
    required this.isCompleted,
    this.onTap,
    this.size = 30,
  });

  final IconData icon;
  final bool isCompleted;
  final VoidCallback? onTap;
  final double size;

  @override
  State<EventCompletionIcon> createState() => _EventCompletionIconState();
}

class _EventCompletionIconState extends State<EventCompletionIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  @override
  void didUpdateWidget(covariant EventCompletionIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isCompleted && !oldWidget.isCompleted) {
      _burst.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final box = widget.size + 12;

    return Semantics(
      button: widget.onTap != null,
      toggled: widget.isCompleted,
      label: widget.isCompleted ? 'Completed. Tap to undo' : 'Mark as done',
      // No ripple: the check pop and ring burst are the feedback. Being an
      // InkResponse still stops the card's own ripple sweeping across it.
      child: InkResponse(
        onTap: widget.onTap,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: SizedBox.square(
          dimension: box,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _burst,
                builder: (context, _) {
                  if (!_burst.isAnimating) return const SizedBox.shrink();
                  final t = Curves.easeOut.transform(_burst.value);
                  return Container(
                    width: box * (0.6 + 0.8 * t),
                    height: box * (0.6 + 0.8 * t),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color.withValues(alpha: 1 - t),
                        width: 3 * (1 - t) + 0.5,
                      ),
                    ),
                  );
                },
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                switchInCurve: Curves.elasticOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: animation,
                  child: RotationTransition(
                    turns: Tween<double>(
                      begin: -0.15,
                      end: 0,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: AppIcon(
                  widget.isCompleted ? Icons.check : widget.icon,
                  key: ValueKey(widget.isCompleted),
                  size: widget.size,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
