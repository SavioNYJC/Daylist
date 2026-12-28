import 'package:daylist/components/event_progress_indicator.dart';
import 'package:daylist/transitions/hero_shuttles.dart';
import 'package:daylist/utils/themes.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class NowPlayingCard extends StatelessWidget {
  const NowPlayingCard({
    super.key,
    required this.eventName,
    this.startTime,
    this.endTime,
    this.onPrevious,
    this.onNext,
    this.onTap,
    this.eventKey,
    this.eventNameHeroTag,
  });

  final String? eventName;
  final DateTime? startTime;
  final DateTime? endTime;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onTap;
  final Object? eventKey;
  final Object? eventNameHeroTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasTimes = startTime != null && endTime != null;
    final time = DateFormat('HHmm');
    final title = Text(
      eventName ?? 'No event',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleMedium?.copyWith(
        height: 1.25,
        color: colors.onSurface,
        fontWeight: FontWeight.bold,
      ),
    );

    final labels = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, ?current],
      ),
      child: Column(
        key: ValueKey(eventKey),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eventNameHeroTag != null)
            Hero(
              createRectTween: linearRectTween,
              tag: eventNameHeroTag!,
              flightShuttleBuilder: scalingHeroShuttle(
                alignment: Alignment.centerLeft,
              ),
              child: title,
            )
          else
            title,
          if (hasTimes)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${time.format(startTime!)} – ${time.format(endTime!)}',
                maxLines: 1,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontSize: AppFontSize.body * 0.85,
                  height: 1.25,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Previous playlist item',
          onPressed: onPrevious,
          style: IconButton.styleFrom(iconSize: 20),
          icon: const Icon(Icons.skip_previous),
        ),
        IconButton.filled(
          tooltip: 'Open now playing',
          onPressed: onTap,
          style: IconButton.styleFrom(fixedSize: const Size.square(44)),
          icon: const Icon(Icons.play_arrow),
        ),
        IconButton(
          tooltip: 'Next playlist item',
          onPressed: onNext,
          style: IconButton.styleFrom(iconSize: 20),
          icon: const Icon(Icons.skip_next),
        ),
      ],
    );

    return Container(
      constraints: const BoxConstraints(maxWidth: 460),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x6605070F),
            offset: Offset(0, 12),
            blurRadius: 32,
          ),
        ],
      ),
      child: Material(
        color: theme.brightness == Brightness.dark
            ? colors.surfaceContainerHigh
            : colors.surface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  // Keep the time range readable beside three 48px tap targets.
                  final textWidth =
                      constraints.maxWidth - 30 - 3 * kMinInteractiveDimension;
                  if (textWidth <
                      MediaQuery.textScalerOf(context).scale(AppFontSize.body) *
                          7) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          labels,
                          const SizedBox(height: 4),
                          Center(child: controls),
                        ],
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 2),
                    child: Row(
                      children: [
                        Expanded(child: labels),
                        const SizedBox(width: 2),
                        controls,
                      ],
                    ),
                  );
                },
              ),
              if (hasTimes)
                EventProgressIndicator(
                  startTime: startTime!,
                  endTime: endTime!,
                  compact: true,
                )
              else
                SizedBox(
                  height: 4,
                  width: double.infinity,
                  child: ColoredBox(color: colors.surfaceContainerHighest),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
