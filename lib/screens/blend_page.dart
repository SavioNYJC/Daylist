import 'package:daylist/components/customappbar.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:daylist/utils/themes.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef BlendDayLoader = Future<BlendDayData> Function(
  BlendConnection connection,
  DateTime day,
);

class BlendPage extends StatefulWidget {
  const BlendPage({super.key, required this.connection, this.dayLoader});

  final BlendConnection connection;
  final BlendDayLoader? dayLoader;

  @override
  State<BlendPage> createState() => _BlendPageState();
}

class _BlendPageState extends State<BlendPage> {
  late final List<DateTime> _availableDays;
  late DateTime _selectedDay;
  late Future<BlendDayData> _day;

  @override
  void initState() {
    super.initState();
    final selectedDates = widget.connection.selectedDates;
    _availableDays = selectedDates.isEmpty ? [DateTime.now()] : selectedDates;
    _selectedDay = _availableDays.first;
    _day = _loadDay(_selectedDay);
  }

  Future<BlendDayData> _loadDay(DateTime day) =>
      widget.dayLoader?.call(widget.connection, day) ??
      BlendService(Supabase.instance.client).loadDay(widget.connection, day);

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = day;
      _day = _loadDay(day);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppbar(
        title: 'You + ${widget.connection.otherUsername}',
        useLiquidGlassBackButton: false,
      ),
      body: SafeArea(
        child: ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              if (widget.connection.description?.isNotEmpty == true) ...[
                _BlendNote(text: widget.connection.description!),
                const SizedBox(height: 20),
              ],
              if (_availableDays.length > 1) ...[
                SizedBox(
                  height: 68,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _availableDays.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final availableDay = _availableDays[index];
                      return _DayChip(
                        day: availableDay,
                        isToday: _isSameDay(availableDay, DateTime.now()),
                        selected: _isSameDay(availableDay, _selectedDay),
                        onTap: () => _selectDay(availableDay),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
              ],
              _DayHeading(
                day: _selectedDay,
                isToday: _isSameDay(_selectedDay, DateTime.now()),
              ),
              const SizedBox(height: 16),
              // Only the schedule reloads when switching days; the header stays.
              FutureBuilder<BlendDayData>(
                future: _day,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        _errorMessage(snapshot.error),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  final day = snapshot.data!;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _ScheduleColumn(
                          title: 'Your day',
                          events: day.myEvents,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ScheduleColumn(
                          title: "${widget.connection.otherUsername}'s day",
                          events: day.otherEvents,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _errorMessage(Object? error) {
    if (error is BlendServiceException) return error.message;
    if (error is PostgrestException && error.code == '42501') {
      return 'You do not have permission to view this schedule. Make sure '
          'the blend is accepted.';
    }
    return 'Could not load the blended schedule. Check your connection and '
        'try again.';
  }

  bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.isToday,
    required this.selected,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected ? colors.onPrimary : colors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: DateFormat.MMMMEEEEd().format(day),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 56,
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                isToday ? 'Today' : DateFormat.E().format(day),
                style: TextStyle(
                  fontSize: AppFontSize.small,
                  color: foreground.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: AppFontSize.title,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayHeading extends StatelessWidget {
  const _DayHeading({required this.day, required this.isToday});

  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isToday ? 'Today' : DateFormat.EEEE().format(day),
          style: TextStyle(
            fontSize: AppFontSize.title,
            fontWeight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
        Text(
          DateFormat.MMMMd().format(day),
          style: TextStyle(
            fontSize: AppFontSize.small,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// The invitation message, shown as a quote rather than a boxed field.
class _BlendNote extends StatelessWidget {
  const _BlendNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.primary, width: 3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: AppFontSize.body,
          fontStyle: FontStyle.italic,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _ScheduleColumn extends StatelessWidget {
  const _ScheduleColumn({required this.title, required this.events});

  final String title;
  final List<ScheduleEvent> events;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppFontSize.body,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (events.isEmpty)
          const _ScheduleCard(
            icon: Icons.event_busy_outlined,
            title: 'No events',
            subtitle: 'Free this day',
            muted: true,
          )
        else
          for (final event in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ScheduleCard(
                icon: eventIconForCodepoint(event.iconCodepoint),
                title: event.name,
                subtitle:
                    '${DateFormat('HHmm').format(event.startTime)} – '
                    '${DateFormat('HHmm').format(event.endTime)}',
              ),
            ),
      ],
    );
  }
}

/// Shared layout for event and empty cards so both columns line up:
/// icon top-left, title + subtitle bottom-left.
class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.muted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final titleColor = muted ? colors.onSurfaceVariant : colors.onSurface;
    return LiquidGlassLens(
      style: Theme.of(context).brightness == Brightness.dark
          ? opaqueCardStyleFor(context)
          : glassCardStyle,
      child: SizedBox(
        height: 112,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 22,
                color: muted ? colors.onSurfaceVariant : colors.primary,
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppFontSize.body,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppFontSize.small,
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
