import 'package:daylist/components/glass.dart';
import 'package:daylist/utils/themes.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/transitions/hero_shuttles.dart';

class NowPlayingCard extends StatelessWidget {
  const NowPlayingCard({
    super.key,
    required this.eventName,
    this.eventIcon,
    this.startTime,
    this.endTime,
    this.onPrevious,
    this.onNext,
    this.onTap,
    this.eventKey,
    this.eventNameHeroTag,
    this.eventIconHeroTag,
    this.maxWidth,
  });

  final String? eventName;
  final IconData? eventIcon;
  final DateTime? startTime;
  final DateTime? endTime;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onTap;
  final Object? eventKey;
  final Object? eventNameHeroTag;
  final Object? eventIconHeroTag;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    Widget withScalingHero(Object? tag, Widget child, Alignment alignment) =>
        tag == null
        ? child
        : Hero(
            createRectTween: linearRectTween,
            tag: tag,
            flightShuttleBuilder: scalingHeroShuttle(alignment: alignment),
            child: child,
          );

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: maxWidth,
        child: Stack(
          children: [
            Positioned.fill(
              child: GlassLens(
                style: glassCardStyleFor(context),
                child: const SizedBox.expand(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Now playing',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, ?current],
                    ),
                    child: Row(
                      // Keep this subtree stable when an event is renamed. The
                      // card Hero carries the label and controls as one surface;
                      // event text must not become its identity.
                      key: ValueKey(
                        eventKey ?? eventNameHeroTag ?? 'now-playing-event',
                      ),
                      children: [
                        withScalingHero(
                          eventIconHeroTag,
                          AppIcon(eventIcon ?? Icons.event_note, size: 32),
                          Alignment.center,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              withScalingHero(
                                eventNameHeroTag,
                                Text(
                                  eventName ?? 'No events active',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: AppFontSize.body,
                                  ),
                                ),
                                Alignment.centerLeft,
                              ),
                              if (startTime != null && endTime != null)
                                Text(
                                  '${DateFormat('HHmm').format(startTime!)} – '
                                  '${DateFormat('HHmm').format(endTime!)}',
                                  style: TextStyle(
                                    color: colorScheme.onSurfaceVariant,
                                    fontSize: AppFontSize.small,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Spacer(),
                        GlassLens(
                          flat: true, // sits on the card's glass
                          style: isDarkMode
                              ? glassButtonStyle.copyWith(
                                  color: const Color(0xFF34323D),
                                )
                              : glassButtonStyle,
                          child: IconButton(
                            tooltip: 'Previous playlist item',
                            onPressed: onPrevious,
                            icon: AppIcon(Icons.skip_previous, size: 30),
                          ),
                        ),
                        const SizedBox(width: 12),
                        GlassLens(
                          flat: true, // sits on the card's glass
                          style: isDarkMode
                              ? glassButtonStyle.copyWith(
                                  color: const Color(0xFF34323D),
                                )
                              : glassButtonStyle,
                          child: IconButton(
                            tooltip: 'Next playlist item',
                            onPressed: onNext,
                            icon: AppIcon(Icons.skip_next, size: 30),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
