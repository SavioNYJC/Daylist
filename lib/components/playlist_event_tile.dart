import 'package:daylist/components/glass.dart';
import 'package:daylist/utils/appearance_preferences.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/event_completion_icon.dart';
import 'package:daylist/components/event_progress_indicator.dart';
import 'package:daylist/components/floating_list_item.dart';
import 'package:daylist/transitions/hero_shuttles.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:daylist/utils/themes.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the event in the now playing view. The tags name this row's
/// Heroes (card, title, icon).
typedef OpenEventCallback = void Function({
  required bool isEditing,
  required String nameHeroTag,
  required String iconHeroTag,
});

/// One event in a playlist. Long-press floats it and shows a menu
/// (complete, edit, delete); tapping the icon toggles completion.
class PlaylistEventTile extends StatelessWidget {
  const PlaylistEventTile({
    super.key,
    required this.event,
    required this.index,
    required this.floatingItemKey,
    required this.isEditingOrder,
    required this.isCompleted,
    required this.isOverdue,
    required this.onToggleCompletion,
    required this.onOpen,
    required this.onDelete,
    required this.onFloatingChanged,
    this.reorderHandleWrapper,
  });

  final Map<String, dynamic> event;
  final int index;
  final GlobalKey<FloatingListItemState> floatingItemKey;
  final bool isEditingOrder;
  final bool isCompleted;
  final bool isOverdue;
  final VoidCallback onToggleCompletion;
  final OpenEventCallback onOpen;
  final VoidCallback onDelete;
  final ValueChanged<bool> onFloatingChanged;
  final Widget Function(Widget child)? reorderHandleWrapper;

  String get _id => event['id'] as String;
  String get _name => event['event_name'] as String;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Every row is a soft card (which separates rows without divider lines);
    // completed rows take the accent tint. Overdue rows stay neutral and get
    // a small "Overdue" label instead of a full-colour fill.
    final statusColor = isCompleted
        ? colors.secondaryContainer
        : colors.surfaceContainerLow;
    final startTime = DateTime.parse(event['start_time'] as String).toLocal();
    final endTime = DateTime.parse(event['end_time'] as String).toLocal();
    final icon = eventIconForCodepoint(event['icon_codepoint'] as int?);
    final reorderHandle = _ReorderHandle(index: index, eventName: _name);
    final wrappedReorderHandle =
        reorderHandleWrapper?.call(reorderHandle) ?? reorderHandle;
    final nameStyle = Theme.of(context).textTheme.headlineSmall!
        .apply(fontSizeDelta: -1);

    return ValueListenableBuilder<double>(
      valueListenable: eventCardOpacity,
      builder: (context, cardOpacity, _) => FloatingListItem(
        key: floatingItemKey,
        enabled: !isEditingOrder,
        onFloatingChanged: onFloatingChanged,
        bottomMenu: _buildMenu(context),
        floatingChild: Stack(
          children: [
            Positioned.fill(
              child: GlassLens(
                style: opaqueCardStyleFor(context),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  color: statusColor.withValues(alpha: cardOpacity),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  title: Row(
                    children: [
                      Hero(
                        createRectTween: linearRectTween,
                        tag: 'floating-playlist-event-icon-$_id',
                        flightShuttleBuilder: scalingHeroShuttle(),
                        child: AppIcon(icon, size: 26),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Hero(
                              createRectTween: linearRectTween,
                              tag: 'floating-playlist-event-name-$_id',
                              flightShuttleBuilder: scalingHeroShuttle(
                                alignment: Alignment.centerLeft,
                              ),
                              child: Text(_name, style: nameStyle),
                            ),
                            if (event['location']
                                case final String location) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  AppIcon(Icons.location_on, size: 24),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      location,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontSize: AppFontSize.small * 0.85,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  subtitle: EventProgressIndicator(
                    startTime: startTime,
                    endTime: endTime,
                  ),
                ),
              ),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: statusColor.withValues(alpha: cardOpacity),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  onTap: isEditingOrder
                      ? null
                      : () => onOpen(
                          isEditing: false,
                          nameHeroTag: 'playlist-event-name-$_id',
                          iconHeroTag: 'playlist-event-icon-$_id',
                        ),
                  title: Hero(
                    createRectTween: linearRectTween,
                    tag: 'playlist-event-name-$_id',
                    flightShuttleBuilder: scalingHeroShuttle(
                      alignment: Alignment.centerLeft,
                    ),
                    child: Text(_name, style: nameStyle),
                  ),
                  leading: Hero(
                    createRectTween: linearRectTween,
                    tag: 'playlist-event-icon-$_id',
                    flightShuttleBuilder: scalingHeroShuttle(),
                    child: EventCompletionIcon(
                      icon: icon,
                      isCompleted: isCompleted,
                      onTap: isEditingOrder ? null : onToggleCompletion,
                    ),
                  ),
                  trailing: AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: isEditingOrder
                          ? wrappedReorderHandle
                          : const SizedBox.shrink(),
                    ),
                  ),
                  subtitle: Row(
                    children: [
                      _AnimatedTime(DateFormat('HHmm').format(startTime)),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 10,
                        child: Divider(color: colors.outline, thickness: 1),
                      ),
                      const SizedBox(width: 8),
                      _AnimatedTime(DateFormat('HHmm').format(endTime)),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: isOverdue
                            ? Padding(
                                padding: const EdgeInsets.only(left: 12),
                                child: Text(
                                  'Overdue',
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(color: colors.error),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final description = event['description'] as String?;
    return GlassLens(
      style: opaqueCardStyleFor(context),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: isCompleted ? 'Undo completion' : 'Mark as done',
                    onPressed: onToggleCompletion,
                    icon: AppIcon(
                      isCompleted ? Icons.refresh : Icons.check_outlined,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    tooltip: 'Edit event',
                    onPressed: () {
                      floatingItemKey.currentState?.fadeOut();
                      onOpen(
                        isEditing: true,
                        nameHeroTag: 'floating-playlist-event-name-$_id',
                        iconHeroTag: 'floating-playlist-event-icon-$_id',
                      );
                    },
                    icon: AppIcon(Icons.edit, size: 25),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    tooltip: 'Delete event',
                    onPressed: onDelete,
                    icon: AppIcon(
                      Icons.delete,
                      size: 25,
                      color: const Color(0xffff3b30),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Divider(
                key: const ValueKey('event-notes-divider'),
                thickness: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              const SizedBox(height: 4),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.5,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      description == null || description.trim().isEmpty
                          ? 'No notes for this event'
                          : description,
                      textAlign: TextAlign.left,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontSize: AppFontSize.body * 0.85),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Odometer-style roll: the new time rises in from below while the old one
/// rises out the top, so both move the same way instead of crossing.
class _AnimatedTime extends StatelessWidget {
  const _AnimatedTime(this.time);

  final String time;

  @override
  Widget build(BuildContext context) {
    final key = ValueKey(time);
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(0, child.key == key ? 0.6 : -0.6),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: Text(
          time,
          key: key,
          // Fixed-width digits stop the row jittering as times change.
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: AppFontSize.body * 0.85,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _ReorderHandle extends StatelessWidget {
  const _ReorderHandle({required this.index, required this.eventName});

  final int index;
  final String eventName;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return ReorderableDragStartListener(
      index: index,
      child: Semantics(
        button: true,
        label: 'Hold to move $eventName',
        // Opaque so the whole box, not just the 2px lines, starts a drag.
        child: Container(
          color: Colors.transparent,
          width: 72,
          height: 64,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 16, height: 2, color: color),
                const SizedBox(height: 3),
                Container(width: 16, height: 2, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
