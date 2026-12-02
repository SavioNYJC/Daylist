import 'package:daylist/utils/themes.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

class NowPlayingCard extends StatelessWidget {
  const NowPlayingCard({
    super.key,
    required this.eventName,
    this.eventIcon,
    this.startTime,
    this.endTime,
    this.onPrevious,
    this.onNext,
    this.onOpenEvent,
    this.onTap,
  });

  final String? eventName;
  final IconData? eventIcon;
  final DateTime? startTime;
  final DateTime? endTime;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onOpenEvent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: LiquidGlassLens(
        style: isDarkMode ? opaqueCardStyleFor(context) : glassCardStyle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Now playing',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    eventIcon ?? Icons.event_note,
                    size: 32,
                    color: colorScheme.onSurface,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          eventName ?? 'No scheduled events',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: AppFontSize.body,
                          ),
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
                  const SizedBox(width: 8),
                  LiquidGlassLens(
                    style: const LiquidGlassStyle(color: Color(0xFF0088FF)),
                    child: IconButton(
                      tooltip: 'Show this event in the playlist',
                      onPressed: onOpenEvent,
                      icon: const Icon(
                        Icons.arrow_forward,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  LiquidGlassLens(
                    style: isDarkMode
                        ? glassButtonStyle.copyWith(
                            color: const Color(0xFF34323D),
                          )
                        : glassButtonStyle,
                    child: IconButton(
                      tooltip: 'Previous playlist item',
                      onPressed: onPrevious,
                      icon: Icon(
                        Icons.skip_previous,
                        color: colorScheme.onSurface,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  LiquidGlassLens(
                    style: isDarkMode
                        ? glassButtonStyle.copyWith(
                            color: const Color(0xFF34323D),
                          )
                        : glassButtonStyle,
                    child: IconButton(
                      tooltip: 'Next playlist item',
                      onPressed: onNext,
                      icon: Icon(
                        Icons.skip_next,
                        color: colorScheme.onSurface,
                        size: 30,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
