import 'package:material_ui/material_ui.dart';

class DayCompletionProgressBar extends StatelessWidget {
  const DayCompletionProgressBar({
    super.key,
    required this.events,
    required this.completedEventIds,
  });

  final List<Map<String, dynamic>> events;
  final Set<String> completedEventIds;

  @override
  Widget build(BuildContext context) {
    var totalMilliseconds = 0;
    var completedMilliseconds = 0;

    for (final event in events) {
      final start = DateTime.parse(event['start_time'] as String).toLocal();
      final end = DateTime.parse(event['end_time'] as String).toLocal();
      final duration = end.difference(start).inMilliseconds;
      if (duration <= 0) continue;

      totalMilliseconds += duration;
      if (completedEventIds.contains(event['id'] as String)) {
        completedMilliseconds += duration;
      }
    }

    final progress = totalMilliseconds == 0
        ? 0.0
        : completedMilliseconds / totalMilliseconds;
    final percent = (progress * 100).round();
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Completed event time',
      value: '$percent%',
      child: SizedBox(
        width: 64,
        child: Column(
          children: [
            Text('$percent%', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: SizedBox(
                    width: 16,
                    height: constraints.maxHeight,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: colorScheme.surfaceContainerHighest,
                          ),
                          Align(
                            alignment: Alignment.topCenter,
                            child: AnimatedFractionallySizedBox(
                              duration: Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                              widthFactor: 1,
                              heightFactor: progress,
                              child: ColoredBox(color: colorScheme.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
