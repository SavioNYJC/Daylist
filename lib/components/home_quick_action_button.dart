import 'package:daylist/utils/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';

class QuickActionButton extends StatelessWidget {
  const QuickActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 5,
        shadowColor: Colors.black26,
        shape: StadiumBorder(
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: 20),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The quick actions above the + button. Opening staggers them up from the
/// button; closing plays the same animation backwards. Only opacity and
/// transforms animate, so nothing around the menu re-lays out.
class QuickActionMenu extends StatefulWidget {
  const QuickActionMenu({
    super.key,
    required this.open,
    required this.children,
  });

  final bool open;

  /// Top to bottom; the bottom one is nearest the + button.
  final List<Widget> children;

  @override
  State<QuickActionMenu> createState() => _QuickActionMenuState();
}

class _QuickActionMenuState extends State<QuickActionMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: widget.open ? 1 : 0,
  );

  @override
  void didUpdateWidget(QuickActionMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open != oldWidget.open) {
      widget.open ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.children.length;
    return IgnorePointer(
      ignoring: !widget.open,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < count; i++)
            _item(widget.children[i], fromButton: count - 1 - i, count: count),
        ],
      ),
    );
  }

  Widget _item(Widget child, {required int fromButton, required int count}) {
    // Nearest the button moves first on open (and so last on close).
    const step = 0.18;
    final start = fromButton * step;
    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        start,
        start + (1 - step * (count - 1)),
        curve: Curves.easeOutCubic,
      ),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.4),
          end: Offset.zero,
        ).animate(animation),
        child: ScaleTransition(
          scale: Tween(begin: 0.85, end: 1.0).animate(animation),
          alignment: Alignment.centerRight,
          child: child,
        ),
      ),
    );
  }
}
