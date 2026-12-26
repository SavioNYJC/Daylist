import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/components/glass.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:daylist/utils/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/event_progress_indicator.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/event_icon_picker.dart';
import 'package:daylist/components/event_location_picker.dart';
import 'package:daylist/transitions/hero_shuttles.dart';
import 'package:intl/intl.dart';

class NowPlayingView extends StatefulWidget {
  const NowPlayingView({
    super.key,
    required this.events,
    required this.initialEventId,
    required this.completedEventIds,
    required this.onToggleCompletion,
    required this.onSaveEventDetails,
    required this.startTime,
    required this.endTime,
    this.onEventSelected,
    required this.isEditing,
    this.eventNameHeroTag,
    this.eventIconHeroTag,
  });

  final List<Map<String, dynamic>> events;
  final String initialEventId;
  final Set<String> completedEventIds;
  final Future<bool> Function(String eventId) onToggleCompletion;
  final Future<void> Function(
    String eventId,
    String eventName, {
    required String? description,
    required String? location,
    required int iconCodepoint,
    required DateTime startTime,
    required DateTime endTime,
  })
  onSaveEventDetails;
  final ValueChanged<String>? onEventSelected;
  final DateTime startTime;
  final DateTime endTime;

  final bool isEditing;
  final Object? eventNameHeroTag;
  final Object? eventIconHeroTag;

  @override
  State<NowPlayingView> createState() => _NowPlayingViewState();
}

class _NowPlayingViewState extends State<NowPlayingView> {
  static const Duration _editAnimationDuration = Duration(milliseconds: 300);

  late int _currentEventIndex;
  late bool _isCompleted;
  bool _isSavingCompletion = false;

  Map<String, dynamic> get _currentEvent => widget.events[_currentEventIndex];

  bool _isEditing = false;
  bool _isSaving = false;

  final TextEditingController eventNameController = TextEditingController();
  final TextEditingController notesController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _startTimeController = TextEditingController();
  final TextEditingController _endTimeController = TextEditingController();
  late DateTime _editingDate;
  late TimeOfDay _editingStartTime;
  late TimeOfDay _editingEndTime;
  late IconData _editingIcon;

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
    _resetEditors();
    _isEditing = widget.isEditing;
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
      if (!_isEditing) _resetEditors();
    }
  }

  @override
  void dispose() {
    eventNameController.dispose();
    notesController.dispose();
    _locationController.dispose();
    _dateController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    super.dispose();
  }

  DateTime _eventTime(String field, DateTime fallback) {
    final value = _currentEvent[field];
    return value is String ? DateTime.parse(value).toLocal() : fallback;
  }

  String _formatTime(TimeOfDay time) =>
      DateFormat.jm().format(DateTime(2000, 1, 1, time.hour, time.minute));

  void _resetEditors() {
    eventNameController.text = _currentEvent['event_name'] as String;
    notesController.text = _currentEvent['description'] as String? ?? '';
    final startTime = _eventTime('start_time', widget.startTime);
    final endTime = _eventTime('end_time', widget.endTime);
    _editingDate = DateTime(startTime.year, startTime.month, startTime.day);
    _editingStartTime = TimeOfDay.fromDateTime(startTime);
    _editingEndTime = TimeOfDay.fromDateTime(endTime);
    _editingIcon = eventIconForCodepoint(
      _currentEvent['icon_codepoint'] as int?,
    );
    _locationController.text = _currentEvent['location'] as String? ?? '';
    _dateController.text = DateFormat.yMMMd().format(_editingDate);
    _startTimeController.text = _formatTime(_editingStartTime);
    _endTimeController.text = _formatTime(_editingEndTime);
  }

  void _startEditing() {
    _resetEditors();
    setState(() => _isEditing = true);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _editingDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _editingDate = DateTime(picked.year, picked.month, picked.day);
      _dateController.text = DateFormat.yMMMd().format(_editingDate);
    });
  }

  Future<void> _pickTime({
    required TimeOfDay current,
    required TextEditingController controller,
    required ValueChanged<TimeOfDay> onPicked,
  }) async {
    final picked = await showTimePicker(context: context, initialTime: current);
    if (picked == null || !mounted) return;
    setState(() {
      onPicked(picked);
      controller.text = _formatTime(picked);
    });
  }

  Future<void> _pickLocation() async {
    final location = await showEventLocationPicker(context);
    if (mounted && location != null) {
      setState(() => _locationController.text = location);
    }
  }

  Future<void> _saveEventDetails() async {
    if (_isSaving) return;
    final eventName = eventNameController.text.trim();
    if (eventName.isEmpty) {
      showAppSnackBar(context, 'Event title cannot be empty.');
      return;
    }

    DateTime at(TimeOfDay time) => DateTime(
      _editingDate.year,
      _editingDate.month,
      _editingDate.day,
      time.hour,
      time.minute,
    ).toUtc();

    final startTime = at(_editingStartTime);
    final endTime = at(_editingEndTime);
    if (!startTime.isBefore(endTime)) {
      showAppSnackBar(context, 'End time must be after start time.');
      return;
    }

    final eventId = _currentEvent['id'] as String;
    setState(() => _isSaving = true);
    try {
      final location = _locationController.text.trim();
      await widget.onSaveEventDetails(
        eventId,
        eventName,
        description: notesController.text,
        location: location.isEmpty ? null : location,
        iconCodepoint: _editingIcon.codePoint,
        startTime: startTime,
        endTime: endTime,
      );
      if (!mounted) return;
      setState(() {
        _currentEvent['event_name'] = eventName;
        _currentEvent['description'] = notesController.text;
        _currentEvent['location'] = location.isEmpty ? null : location;
        _currentEvent['icon_codepoint'] = _editingIcon.codePoint;
        _currentEvent['start_time'] = startTime.toIso8601String();
        _currentEvent['end_time'] = endTime.toIso8601String();
        _isEditing = false;
      });
      showAppSnackBar(context, 'Event details saved.');
    } catch (error) {
      debugPrint('Saving event details failed: $error');
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Could not save event details. ${userFacingError(error)}',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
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

  Widget _editTransitionBuilder(Widget child, Animation<double> animation) {
    final offsetAnimation = Tween<Offset>(
      begin: const Offset(0, -0.5),
      end: Offset.zero,
    ).animate(animation);

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: offsetAnimation, child: child),
    );
  }

  Widget _editFieldSwitcher({required bool isVisible, required Widget child}) =>
      AnimatedSwitcher(
        duration: _editAnimationDuration,
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: _editTransitionBuilder,
        child: isVisible ? child : const SizedBox.shrink(),
      );

  InputDecoration _editFieldDecoration(String label, IconData icon) =>
      InputDecoration(
        labelText: label,
        suffixIcon: AppIcon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
        ),
      );

  Widget _rightSkipTransitionBuilder(
    Widget child,
    Animation<double> animation,
  ) {
    final offsetAnimation = Tween<Offset>(
      begin: const Offset(0.5, 0),
      end: Offset.zero,
    ).animate(animation);

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: offsetAnimation, child: child),
    );
  }

  Widget _leftSkipTransitionBuilder(Widget child, Animation<double> animation) {
    final offsetAnimation = Tween<Offset>(
      begin: const Offset(-0.5, 0),
      end: Offset.zero,
    ).animate(animation);

    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: offsetAnimation, child: child),
    );
  }

  // Heroes only fly back to where the page came from while it still shows
  // that event; after stepping to another one they would land on the wrong
  // row, so the page then just slides away.
  bool get _showsInitialEvent => _currentEvent['id'] == widget.initialEventId;

  Widget _withEventNameHero(Widget child) {
    final tag = widget.eventNameHeroTag;
    if (tag == null || !_showsInitialEvent) return child;
    return Hero(
      createRectTween: linearRectTween,
      tag: tag,
      flightShuttleBuilder: scalingHeroShuttle(alignment: Alignment.centerLeft),
      child: child,
    );
  }

  Widget _withEventIconHero(Widget child) {
    final tag = widget.eventIconHeroTag;
    if (tag == null || !_showsInitialEvent) return child;
    return Hero(
      createRectTween: linearRectTween,
      tag: tag,
      flightShuttleBuilder: scalingHeroShuttle(),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardStyle = glassCardStyleFor(context);
    final eventLocation = _currentEvent['location'] as String?;
    final notesText = _currentEvent['description'] as String?;
    final currentStartTime = _eventTime('start_time', widget.startTime);
    final currentEndTime = _eventTime('end_time', widget.endTime);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: CustomAppbar(
        title: "Now Playing",
        action: GlassLens(
          child: IconButton(
            tooltip: _isEditing ? 'Save event details' : 'Edit event details',
            onPressed: _isSaving
                ? null
                : _isEditing
                ? _saveEventDetails
                : _startEditing,
            icon: _isSaving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : AppIcon(_isEditing ? Icons.check : Icons.edit),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSize(
                  duration: _editAnimationDuration,
                  curve: Curves.easeInOut,
                  alignment: Alignment.topCenter,
                  child: Stack(
                    children: [
                      // Positioned.fill(
                      //   child: GlassLens(
                      //     style: cardStyle,
                      //     child: const SizedBox.expand(),
                      //   ),
                      // ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: AnimatedSize(
                                duration: _editAnimationDuration,
                                curve: Curves.easeInOut,
                                alignment: Alignment.topLeft,
                                child: AnimatedSwitcher(
                                  duration: _editAnimationDuration,
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: _editTransitionBuilder,
                                  child: _isEditing
                                      ? _withEventNameHero(
                                          Material(
                                            color: Colors.transparent,
                                            child: TextField(
                                              key: const ValueKey(
                                                'event-title-field',
                                              ),
                                              controller: eventNameController,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .headlineMedium,
                                            ),
                                          ),
                                        )
                                      : Align(
                                          alignment: Alignment.centerLeft,
                                          child: _withEventNameHero(
                                            Text(
                                              key: const ValueKey(
                                                'event-title-text',
                                              ),
                                              _currentEvent['event_name']
                                                  as String,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .headlineMedium,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                            SizedBox(height: 12),
                            AnimatedSize(
                              duration: _editAnimationDuration,
                              curve: Curves.easeInOut,
                              alignment: Alignment.topCenter,
                              child: Column(
                                children: [
                                  _editFieldSwitcher(
                                    isVisible: _isEditing,
                                    child: TextField(
                                      key: const ValueKey('event-date-field'),
                                      controller: _dateController,
                                      readOnly: true,
                                      enabled: !_isSaving,
                                      onTap: _pickDate,
                                      decoration: _editFieldDecoration(
                                        'Date',
                                        Icons.calendar_today,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: _isEditing ? 12 : 0),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _editFieldSwitcher(
                                          isVisible: _isEditing,
                                          child: TextField(
                                            key: const ValueKey(
                                              'event-start-time-field',
                                            ),
                                            controller: _startTimeController,
                                            readOnly: true,
                                            enabled: !_isSaving,
                                            onTap: () => _pickTime(
                                              current: _editingStartTime,
                                              controller: _startTimeController,
                                              onPicked: (value) =>
                                                  _editingStartTime = value,
                                            ),
                                            decoration: _editFieldDecoration(
                                              'Start Time',
                                              Icons.access_time,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _editFieldSwitcher(
                                          isVisible: _isEditing,
                                          child: TextField(
                                            key: const ValueKey(
                                              'event-end-time-field',
                                            ),
                                            controller: _endTimeController,
                                            readOnly: true,
                                            enabled: !_isSaving,
                                            onTap: () => _pickTime(
                                              current: _editingEndTime,
                                              controller: _endTimeController,
                                              onPicked: (value) =>
                                                  _editingEndTime = value,
                                            ),
                                            decoration: _editFieldDecoration(
                                              'End Time',
                                              Icons.access_time,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: _isEditing ? 12 : 0),
                                  _editFieldSwitcher(
                                    isVisible: _isEditing,
                                    child: TextField(
                                      key: const ValueKey(
                                        'event-location-field',
                                      ),
                                      controller: _locationController,
                                      readOnly: true,
                                      enabled: !_isSaving,
                                      onTap: _pickLocation,
                                      decoration: _editFieldDecoration(
                                        'Location',
                                        Icons.location_on,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: _isEditing ? 12 : 0),
                                ],
                              ),
                            ),
                            if (!_isEditing && eventLocation != null) ...[
                              Row(
                                children: [
                                  AppIcon(Icons.location_pin, size: 24),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      eventLocation,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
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
                                    padding: const EdgeInsets.all(32),
                                    child: _isEditing
                                        ? EventIconPickerButton(
                                            icon: _editingIcon,
                                            onChanged: (icon) => setState(
                                              () => _editingIcon = icon,
                                            ),
                                          )
                                        : _withEventIconHero(
                                            AppIcon(
                                              eventIconForCodepoint(
                                                _currentEvent['icon_codepoint']
                                                    as int?,
                                              ),
                                              size: 80,
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: EventProgressIndicator(
                                startTime: currentStartTime,
                                endTime: currentEndTime,
                              ),
                            ),
                            SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedSwitcher(
                                  duration: _editAnimationDuration,
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: _leftSkipTransitionBuilder,
                                  child: _isEditing
                                      ? SizedBox.shrink()
                                      : GlassLens(
                                          flat:
                                              true, // sits on the card's glass
                                          style: isDarkMode
                                              ? glassButtonStyle.copyWith(
                                                  color: const Color(
                                                    0xFF34323D,
                                                  ),
                                                )
                                              : glassButtonStyle,
                                          child: IconButton(
                                            tooltip: 'Previous playlist item',
                                            onPressed:
                                                !_isEditing &&
                                                    widget.events.length > 1
                                                ? () => _stepEvent(-1)
                                                : null,
                                            icon: AppIcon(
                                              Icons.skip_previous,
                                              size: 30,
                                            ),
                                          ),
                                        ),
                                ),
                                !_isEditing
                                    ? const SizedBox(width: 16)
                                    : SizedBox.shrink(),
                                Expanded(
                                  child: AnimatedSwitcher(
                                    duration: _editAnimationDuration,
                                    switchInCurve: Curves.easeOut,
                                    switchOutCurve: Curves.easeIn,
                                    transitionBuilder: _editTransitionBuilder,
                                    child: _isEditing
                                        ? const SizedBox.shrink(
                                            key: ValueKey(
                                              'completion-action-hidden',
                                            ),
                                          )
                                        : GlassButton(
                                            key: const ValueKey(
                                              'mark-as-done-button',
                                            ),
                                            flat: true, // sits on the card's glass
                                            style: glassButtonStyle,
                                            onPressed: _isSavingCompletion
                                                ? null
                                                : _toggleCompletion,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                _isSavingCompletion
                                                    ? const SizedBox.square(
                                                        dimension: 18,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                            ),
                                                      )
                                                    : AppIcon(
                                                        _isCompleted
                                                            ? Icons.undo
                                                            : Icons
                                                                  .check_circle_outline,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurface,
                                                      ),
                                                SizedBox(width: 12),
                                                // Shrinks rather than clipping on
                                                // narrow screens or large text.
                                                Flexible(
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      _isCompleted
                                                          ? "Undo"
                                                          : "Mark as done",
                                                      maxLines: 1,
                                                      style: TextStyle(
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurface,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                  ),
                                ),
                                !_isEditing
                                    ? const SizedBox(width: 16)
                                    : SizedBox.shrink(),
                                AnimatedSwitcher(
                                  duration: _editAnimationDuration,
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder:
                                      _rightSkipTransitionBuilder,
                                  child: _isEditing
                                      ? SizedBox.shrink()
                                      : GlassLens(
                                          flat:
                                              true, // sits on the card's glass
                                          style: isDarkMode
                                              ? glassButtonStyle.copyWith(
                                                  color: const Color(
                                                    0xFF34323D,
                                                  ),
                                                )
                                              : glassButtonStyle,
                                          child: IconButton(
                                            tooltip: 'Next playlist item',
                                            onPressed:
                                                !_isEditing &&
                                                    widget.events.length > 1
                                                ? () => _stepEvent(1)
                                                : null,
                                            icon: AppIcon(
                                              Icons.skip_next,
                                              size: 30,
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                AnimatedSize(
                  duration: _editAnimationDuration,
                  curve: Curves.easeInOut,
                  alignment: Alignment.topCenter,
                  child: GlassLens(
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
                          Divider(thickness: 1),
                          SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: AnimatedSize(
                              duration: _editAnimationDuration,
                              curve: Curves.easeInOut,
                              alignment: Alignment.topLeft,
                              child: AnimatedSwitcher(
                                duration: _editAnimationDuration,
                                switchInCurve: Curves.easeOut,
                                switchOutCurve: Curves.easeIn,
                                transitionBuilder: _editTransitionBuilder,
                                child: _isEditing
                                    ? TextField(
                                        key: const ValueKey(
                                          'event-notes-field',
                                        ),
                                        controller: notesController,
                                        minLines: 3,
                                        maxLines: null,
                                        decoration: const InputDecoration(
                                          hintText: 'Add notes',
                                        ),
                                      )
                                    : Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          key: const ValueKey(
                                            'event-notes-text',
                                          ),
                                          notesText ??
                                              "No notes written for this event",
                                          softWrap: true,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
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
