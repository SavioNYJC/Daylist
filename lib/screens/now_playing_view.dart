import 'package:daylist/components/customappbar.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:daylist/utils/themes.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/event_progress_indicator.dart';

class NowPlayingView extends StatefulWidget {
  const NowPlayingView({
    super.key,
    required this.events,
    required this.initialEventId,
    required this.completedEventIds,
    required this.onToggleCompletion,
    required this.startTime,
    required this.endTime,
    this.onEventSelected,
  });

  final List<Map<String, dynamic>> events;
  final String initialEventId;
  final Set<String> completedEventIds;
  final Future<bool> Function(String eventId) onToggleCompletion;
  final ValueChanged<String>? onEventSelected;
  final DateTime startTime;
  final DateTime endTime;

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView> {
  late int _currentEventIndex;
  late bool _isCompleted;
  bool _isSavingCompletion = false;

  Map<String, dynamic> get _currentEvent => widget.events[_currentEventIndex];

  int _initialEventIndex() {
    final index = widget.events.indexWhere(
      (event) => event['id'] == widget.initialEventId,
    );
    return index < 0 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    _currentEventIndex = _initialEventIndex();
    _isCompleted = widget.completedEventIds.contains(
      _currentEvent['id'] as String,
    );
  }

  @override
  void didUpdateWidget(covariant NowPlayingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events != widget.events ||
        oldWidget.initialEventId != widget.initialEventId) {
      _currentEventIndex = _initialEventIndex();
      _isCompleted = widget.completedEventIds.contains(
        _currentEvent['id'] as String,
      );
    }
  }

  void _stepEvent(int step) {
    if (widget.events.length < 2) return;
    final nextIndex = (_currentEventIndex + step)
        .clamp(0, widget.events.length - 1)
        .toInt();
    if (nextIndex == _currentEventIndex) return;

    final nextEvent = widget.events[nextIndex];
    final nextEventId = nextEvent['id'] as String;
    setState(() {
      _currentEventIndex = nextIndex;
      _isCompleted = widget.completedEventIds.contains(nextEventId);
    });
    widget.onEventSelected?.call(nextEventId);
  }

  Future<void> _toggleCompletion() async {
    if (_isSavingCompletion) return;
    final eventId = _currentEvent['id'] as String;
    setState(() => _isSavingCompletion = true);
    try {
      final isCompleted = await widget.onToggleCompletion(eventId);
      if (mounted && _currentEvent['id'] == eventId) {
        setState(() => _isCompleted = isCompleted);
      }
    } finally {
      if (mounted) setState(() => _isSavingCompletion = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardStyle = isDarkMode ? opaqueCardStyleFor(context) : glassCardStyle;
    final eventLocation = _currentEvent['location'] as String?;
    final notesText = _currentEvent['description'] as String?;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppbar(title: "Now Playing"),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LiquidGlassLens(
                  style: cardStyle,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentEvent['event_name'] as String,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        SizedBox(height: 12),
                        if (eventLocation != null) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.location_pin,
                                size: 24,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              const SizedBox(width: 10),
                              Text(eventLocation),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(30),
                                child: Icon(
                                  eventIconForCodepoint(
                                    _currentEvent['icon_codePoint'] as int?,
                                  ),
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  size: 80,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: EventProgressIndicator(
                            startTime: widget.startTime,
                            endTime: widget.endTime,
                          ),
                        ),
                        SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            LiquidGlassLens(
                              style: isDarkMode
                                  ? glassButtonStyle.copyWith(
                                      color: const Color(0xFF34323D),
                                    )
                                  : glassButtonStyle,
                              child: IconButton(
                                tooltip: 'Previous playlist item',
                                onPressed: widget.events.length > 1
                                    ? () => _stepEvent(-1)
                                    : null,
                                icon: Icon(
                                  Icons.skip_previous,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  size: 30,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: LiquidGlassButton(
                                style: glassButtonStyle,
                                onPressed: _isSavingCompletion
                                    ? null
                                    : _toggleCompletion,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _isSavingCompletion
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Icon(
                                            _isCompleted
                                                ? Icons.undo
                                                : Icons.check_circle_outline,
                                            color: Colors.black,
                                          ),
                                    SizedBox(width: 12),
                                    Text(
                                      _isCompleted
                                          ? "Undo completion"
                                          : "Mark as done",
                                      style: TextStyle(color: Colors.black),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            LiquidGlassLens(
                              style: isDarkMode
                                  ? glassButtonStyle.copyWith(
                                      color: const Color(0xFF34323D),
                                    )
                                  : glassButtonStyle,
                              child: IconButton(
                                tooltip: 'Next playlist item',
                                onPressed: widget.events.length > 1
                                    ? () => _stepEvent(1)
                                    : null,
                                icon: Icon(
                                  Icons.skip_next,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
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
                const SizedBox(height: 20),
                LiquidGlassLens(
                  style: cardStyle,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Notes",
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Text(
                              notesText ?? "Notes not found",
                              softWrap: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
