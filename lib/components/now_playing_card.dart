import 'package:daylist/utils/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:intl/intl.dart';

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
    return GestureDetector(
      onTap: onTap,
      child: LiquidGlassLens(
        style: glassCardStyle,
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
                    color: Colors.black,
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
                          style: const TextStyle(
                            color: Color(0xFF514B59),
                            fontSize: 16,
                          ),
                        ),
                        if (startTime != null && endTime != null)
                          Text(
                            '${DateFormat('HHmm').format(startTime!)} – '
                            '${DateFormat('HHmm').format(endTime!)}',
                            style: const TextStyle(
                              color: Color(0xFF514B59),
                              fontSize: 13,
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
                    style: glassButtonStyle,
                    child: IconButton(
                      tooltip: 'Previous playlist item',
                      onPressed: onPrevious,
                      icon: const Icon(
                        Icons.skip_previous,
                        color: Colors.black,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  LiquidGlassLens(
                    style: glassButtonStyle,
                    child: IconButton(
                      tooltip: 'Next playlist item',
                      onPressed: onNext,
                      icon: const Icon(
                        Icons.skip_next,
                        color: Colors.black,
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
