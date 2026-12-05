import 'package:daylist/utils/themes.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';

/// Lets the user toggle several days at once. Returns null when cancelled.
Future<Set<DateTime>?> showMultiDatePicker(
  BuildContext context, {
  required Set<DateTime> initialDates,
  required DateTime firstDate,
  required DateTime lastDate,
  required int maxDates,
}) {
  return showDialog<Set<DateTime>>(
    context: context,
    builder: (_) => _MultiDatePickerDialog(
      initialDates: initialDates,
      firstDate: firstDate,
      lastDate: lastDate,
      maxDates: maxDates,
    ),
  );
}

class _MultiDatePickerDialog extends StatefulWidget {
  const _MultiDatePickerDialog({
    required this.initialDates,
    required this.firstDate,
    required this.lastDate,
    required this.maxDates,
  });

  final Set<DateTime> initialDates;
  final DateTime firstDate;
  final DateTime lastDate;
  final int maxDates;

  @override
  State<_MultiDatePickerDialog> createState() => _MultiDatePickerDialogState();
}

class _MultiDatePickerDialogState extends State<_MultiDatePickerDialog> {
  static const _accent = Color(0xFF8476A7);

  late final Set<DateTime> _selected = {...widget.initialDates};
  late DateTime _month = DateTime(
    widget.firstDate.year,
    widget.firstDate.month,
  );
  // Direction of the last month change, so the grid slides the right way.
  int _direction = 1;

  bool get _canGoBack =>
      _month.isAfter(DateTime(widget.firstDate.year, widget.firstDate.month));
  bool get _canGoForward =>
      _month.isBefore(DateTime(widget.lastDate.year, widget.lastDate.month));

  void _changeMonth(int step) => setState(() {
    _direction = step;
    _month = DateTime(_month.year, _month.month + step);
  });

  void _toggle(DateTime day) => setState(() {
    if (!_selected.remove(day) && _selected.length < widget.maxDates) {
      _selected.add(day);
    }
  });

  Widget _buildGrid(ColorScheme colors) {
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final leadingBlanks = (_month.weekday - DateTime.monday) % 7;
    return GridView.count(
      key: ValueKey(_month),
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < leadingBlanks; i++) const SizedBox.shrink(),
        for (var d = 1; d <= daysInMonth; d++)
          _buildDay(DateTime(_month.year, _month.month, d), colors),
      ],
    );
  }

  Widget _buildDay(DateTime day, ColorScheme colors) {
    final isSelected = _selected.contains(day);
    final inRange =
        !day.isBefore(widget.firstDate) && !day.isAfter(widget.lastDate);
    final enabled =
        inRange && (isSelected || _selected.length < widget.maxDates);
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: DateFormat.yMMMMd().format(day),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? () => _toggle(day) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? _accent : Colors.transparent,
              border: DateUtils.isSameDay(day, widget.firstDate) && !isSelected
                  ? Border.all(color: _accent)
                  : null,
            ),
            alignment: Alignment.center,
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                color: isSelected
                    ? Colors.white
                    : enabled
                    ? colors.onSurface
                    : colors.onSurface.withValues(alpha: 0.3),
              ),
              child: Text('${day.day}'),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Monday-first weekday initials, localised.
    final weekdays = [
      for (var i = 0; i < 7; i++)
        DateFormat.E().format(DateTime(2024, 1, 1 + i)).substring(0, 1),
    ];

    return AlertDialog(
      backgroundColor: colors.surface,
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: _canGoBack ? () => _changeMonth(-1) : null,
                  icon: const AppIcon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    DateFormat.yMMMM().format(_month),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: AppFontSize.large,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: _canGoForward ? () => _changeMonth(1) : null,
                  icon: const AppIcon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final w in weekdays)
                  Expanded(
                    child: Text(
                      w,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) {
                  final isIncoming = child.key == ValueKey(_month);
                  final dx = (isIncoming ? 0.25 : -0.25) * _direction;
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: Offset(dx, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                child: _buildGrid(colors),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${_selected.length} of ${widget.maxDates} days selected',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: AppFontSize.small,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
