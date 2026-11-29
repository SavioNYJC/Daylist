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
  });

  final DateTime startTime;
  final DateTime endTime;
  final DateTime Function()? clock;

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
    if (oldWidget.clock != widget.clock) {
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(
            _formatTime(widget.startTime),
            style: const TextStyle(color: Colors.black87, fontSize: 14),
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
                            painter: _ProgressTrackPainter(progress: _progress),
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
                          style: const TextStyle(
                            color: Color(0xFF514B59),
                            fontSize: 13,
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
            style: const TextStyle(color: Colors.black87, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _ProgressTrackPainter extends CustomPainter {
  const _ProgressTrackPainter({required this.progress});

  final double progress;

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
        ..color = const Color(0xFFB9C9EB)
        ..style = PaintingStyle.fill,
    );
    if (progress > 0) {
      canvas.drawRRect(
        fillRect,
        Paint()
          ..color = const Color(0xFF7895D0)
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressTrackPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
