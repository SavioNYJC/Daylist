import 'package:daylist/utils/themes.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class EventProgressIndicator extends StatefulWidget {
  const EventProgressIndicator({
    super.key,
    required this.startTime,
    required this.endTime,
    this.clock,
    this.compact = false,
  });

  final DateTime startTime;
  final DateTime endTime;
  final DateTime Function()? clock;
  final bool compact;

  @override
  State<EventProgressIndicator> createState() => _EventProgressIndicatorState();
}

class _EventProgressIndicatorState extends State<EventProgressIndicator> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = _readClock();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() => _now = _readClock());
    });
  }

  @override
  void didUpdateWidget(covariant EventProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock ||
        oldWidget.startTime != widget.startTime ||
        oldWidget.endTime != widget.endTime) {
      _now = _readClock();
    }
  }

  DateTime _readClock() => widget.clock?.call() ?? DateTime.now();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  double get _progress {
    final duration = widget.endTime.difference(widget.startTime);
    if (duration <= Duration.zero) return 0;
    return (_now.difference(widget.startTime).inMilliseconds /
            duration.inMilliseconds)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  String _formatTime(DateTime time) => DateFormat('HHmm').format(time);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (widget.compact) {
      return LinearProgressIndicator(
        value: _progress,
        semanticsLabel: 'Event progress',
        minHeight: 4,
        color: colorScheme.primary,
        backgroundColor: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.zero,
        trackGap: 0,
        stopIndicatorRadius: 0,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(
            _formatTime(widget.startTime),
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: AppFontSize.small * 0.85,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 40,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const labelWidth = 48.0;
                  final left =
                      (constraints.maxWidth * _progress - labelWidth / 2)
                          .clamp(
                            0.0,
                            math.max(0, constraints.maxWidth - labelWidth),
                          )
                          .toDouble();

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          label: 'Event progress',
                          value: '${(_progress * 100).round()}%',
                          child: CustomPaint(
                            painter: _ProgressTrackPainter(
                              progress: _progress,
                              trackColor: colorScheme.surfaceContainerHighest,
                              fillColor: colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: left,
                        top: 0,
                        width: labelWidth,
                        child: Text(
                          _formatTime(_now),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: AppFontSize.small * 0.85,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatTime(widget.endTime),
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: AppFontSize.small * 0.85,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressTrackPainter extends CustomPainter {
  const _ProgressTrackPainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
  });

  final double progress;
  final Color trackColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    const trackHeight = 8.0;
    const trackBottomPadding = 9.0;
    final centerY = size.height - trackBottomPadding - trackHeight / 2;
    final startX = trackHeight / 2;
    final endX = size.width - trackHeight / 2;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        startX,
        centerY - trackHeight / 2,
        endX,
        centerY + trackHeight / 2,
      ),
      const Radius.circular(trackHeight),
    );
    final fillEndX = startX + (endX - startX) * progress;
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        startX,
        centerY - trackHeight / 2,
        fillEndX,
        centerY + trackHeight / 2,
      ),
      const Radius.circular(trackHeight),
    );

    canvas.drawRRect(
      trackRect,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.fill,
    );
    if (progress > 0) {
      canvas.drawRRect(
        fillRect,
        Paint()
          ..color = fillColor
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressTrackPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.fillColor != fillColor;
}
