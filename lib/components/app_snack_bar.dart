import 'dart:async';

import 'package:daylist/components/app_icon.dart';
import 'package:material_ui/material_ui.dart';

/// A notification on screen. [closed] completes when it goes away, whether
/// it timed out, was swiped off, Undo was tapped, or a newer one replaced it.
class AppNotice {
  const AppNotice._(this.closed);

  final Future<void> closed;
}

OverlayEntry? _currentEntry;
VoidCallback? _closeCurrent;

/// The app's one notification: a floating rounded card in the same colours
/// as the glass cards, always at the same place at the bottom of the screen
/// (above the keyboard when it's open), over every page, sheet and dialog.
/// It is not a SnackBar, whose position depends on each page's buttons and
/// bars. A newer notification replaces the current one.
AppNotice showAppSnackBar(
  BuildContext context,
  String message, {
  IconData? icon,
  VoidCallback? onUndo,
}) {
  _closeCurrent?.call();
  final overlay = Overlay.of(context, rootOverlay: true);
  final done = Completer<void>();
  late final OverlayEntry entry;

  void close() {
    if (entry.mounted) entry.remove();
    if (!done.isCompleted) done.complete();
    if (identical(_currentEntry, entry)) {
      _currentEntry = null;
      _closeCurrent = null;
    }
  }

  entry = OverlayEntry(
    builder: (_) => _NoticeView(
      message: message,
      icon: icon,
      onUndo: onUndo,
      duration: Duration(seconds: onUndo == null ? 3 : 5),
      onClosed: close,
    ),
  );
  _currentEntry = entry;
  _closeCurrent = close;
  overlay.insert(entry);
  return AppNotice._(done.future);
}

class _NoticeView extends StatefulWidget {
  const _NoticeView({
    required this.message,
    required this.icon,
    required this.onUndo,
    required this.duration,
    required this.onClosed,
  });

  final String message;
  final IconData? icon;
  final VoidCallback? onUndo;
  final Duration duration;
  final VoidCallback onClosed;

  @override
  State<_NoticeView> createState() => _NoticeViewState();
}

class _NoticeViewState extends State<_NoticeView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 200),
  )..forward();
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Timer _timer = Timer(widget.duration, _dismiss);

  @override
  void initState() {
    super.initState();
    _timer; // Start the countdown.
  }

  Future<void> _dismiss() async {
    _timer.cancel();
    if (!mounted) return;
    await _controller.reverse();
    widget.onClosed();
  }

  @override
  void dispose() {
    _timer.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final bottom =
        16 +
        (media.viewInsets.bottom > 0
            ? media.viewInsets.bottom
            : media.padding.bottom);
    final onUndo = widget.onUndo;

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottom,
      child: SafeArea(
        top: false,
        bottom: false,
        child: FadeTransition(
          opacity: _curve,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.5),
              end: Offset.zero,
            ).animate(_curve),
            child: Dismissible(
              key: UniqueKey(),
              onDismissed: (_) {
                _timer.cancel();
                widget.onClosed();
              },
              child: Semantics(
                liveRegion: true,
                child: Material(
                  elevation: 6,
                  shadowColor: Colors.black38,
                  color: isDark
                      ? const Color(0xF2202027)
                      : const Color(0xF7FFFFFF),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: colors.outlineVariant),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      onUndo == null ? 14 : 6,
                      onUndo == null ? 18 : 8,
                      onUndo == null ? 14 : 6,
                    ),
                    child: Row(
                      children: [
                        if (widget.icon case final icon?) ...[
                          AppIcon(icon, size: 22, color: colors.primary),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Text(
                            widget.message,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (onUndo != null)
                          TextButton(
                            onPressed: () {
                              onUndo();
                              _dismiss();
                            },
                            child: Text(
                              'Undo',
                              style: TextStyle(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
