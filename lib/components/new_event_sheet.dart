import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/components/glass.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/event_icon_picker.dart';
import 'package:daylist/components/event_location_picker.dart';
import 'package:daylist/utils/event_time_overlap.dart';
import 'package:daylist/utils/add_content.dart';
import 'package:daylist/utils/themes.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the "Create new event" sheet. Completes with true once an event
/// has been saved to [playlistId].
Future<bool> showNewEventSheet(
  BuildContext context, {
  required String playlistId,
  required DateTime? initialDate,
  required int position,
}) async {
  final created = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Theme.of(context).colorScheme.surface,
    isScrollControlled: true,
    builder: (_) => _NewEventSheet(
      playlistId: playlistId,
      initialDate: initialDate,
      position: position,
    ),
  );
  return created ?? false;
}

class _NewEventSheet extends StatefulWidget {
  const _NewEventSheet({
    required this.playlistId,
    required this.initialDate,
    required this.position,
  });

  final String playlistId;
  final DateTime? initialDate;
  final int position;

  @override
  State<_NewEventSheet> createState() => _NewEventSheetState();
}

class _NewEventSheetState extends State<_NewEventSheet> {
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  final _name = TextEditingController();
  final _date = TextEditingController();
  final _startTimeText = TextEditingController();
  final _endTimeText = TextEditingController();
  final _location = TextEditingController();
  final _notes = TextEditingController();

  late DateTime? _eventDate = widget.initialDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  IconData _icon = Icons.build;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (_eventDate case final date?) {
      _date.text = DateFormat.yMMMd().format(date);
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _date,
      _startTimeText,
      _endTimeText,
      _location,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  InputDecoration _decoration(String hint, [IconData? suffixIcon]) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: BorderSide(color: color),
    );
    return InputDecoration(
      hintText: hint,
      suffixIcon: suffixIcon == null ? null : AppIcon(suffixIcon),
      border: border(colors.outline),
      focusedBorder: border(colors.primary),
    );
  }

  Future<void> _pickDate() async {
    final localizations = MaterialLocalizations.of(context);
    final picked = await showDatePicker(
      context: context,
      initialDate: _eventDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    _eventDate = DateTime(picked.year, picked.month, picked.day);
    _date.text = localizations.formatMediumDate(picked);
  }

  Future<TimeOfDay?> _pickTime(
    TimeOfDay? current,
    TextEditingController text,
  ) async {
    final localizations = MaterialLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: current ?? TimeOfDay.now(),
    );
    if (picked != null) text.text = localizations.formatTimeOfDay(picked);
    return picked ?? current;
  }

  Future<void> _pickLocation() async {
    final location = await showEventLocationPicker(context);
    if (mounted && location != null) _location.text = location;
  }

  String? _trimmedOrNull(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _create() async {
    if (_isSaving) return;
    final date = _eventDate;
    final start = _startTime;
    final end = _endTime;
    final missingFields = [
      if (_name.text.trim().isEmpty) 'Name',
      if (date == null) 'Date',
      if (start == null) 'Start Time',
      if (end == null) 'End Time',
    ];
    if (missingFields.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Missing required fields'),
          content: Text('Please complete: ${missingFields.join(', ')}.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    if (end!.hour * 60 + end.minute <= start!.hour * 60 + start.minute) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Invalid event time'),
          content: const Text('End time must be after start time.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    DateTime at(TimeOfDay time) => DateTime(
      date!.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    ).toUtc();

    setState(() => _isSaving = true);
    try {
      await addEventData(
        eventName: _name.text.trim(),
        description: _trimmedOrNull(_notes),
        location: _trimmedOrNull(_location),
        startTime: at(start),
        endTime: at(end),
        iconCodepoint: _icon.codePoint,
        playlistId: widget.playlistId,
        position: widget.position,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('Creating event failed: $error');
      if (!mounted) return;
      setState(() => _isSaving = false);
      final message = error is EventTimeOverlapException
          ? 'This event overlaps with another event in this playlist.'
          : userFacingError(error);
      showAppSnackBar(
        context,
        message,
        messenger: _scaffoldMessengerKey.currentState,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 10);
    return Stack(
      children: [
        // Follows the keyboard frame by frame; an animated padding would
        // restart its tween every frame and lag behind it.
        Padding(
          padding: EdgeInsets.fromLTRB(
            10,
            10,
            10,
            MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Create new event',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                gap,
                Row(
                  children: [
                    EventIconPickerButton(
                      icon: _icon,
                      onChanged: (icon) => setState(() => _icon = icon),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _name,
                        decoration: _decoration('Name'),
                      ),
                    ),
                  ],
                ),
                gap,
                TextField(
                  controller: _date,
                  readOnly: true,
                  onTap: _pickDate,
                  decoration: _decoration('Date', Icons.calendar_today),
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _startTimeText,
                        readOnly: true,
                        onTap: () async => _startTime = await _pickTime(
                          _startTime,
                          _startTimeText,
                        ),
                        decoration: _decoration(
                          'Start Time',
                          Icons.access_time,
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: TextField(
                        controller: _endTimeText,
                        readOnly: true,
                        onTap: () async =>
                            _endTime = await _pickTime(_endTime, _endTimeText),
                        decoration: _decoration('End Time', Icons.access_time),
                      ),
                    ),
                  ],
                ),
                gap,
                TextField(
                  controller: _location,
                  readOnly: true,
                  onTap: _pickLocation,
                  decoration: _decoration('Location', Icons.location_on),
                ),
                gap,
                TextField(
                  controller: _notes,
                  maxLines: 6,
                  minLines: 3,
                  decoration: _decoration('Add notes...'),
                ),
                const SizedBox(height: 20),
                GlassButton(
                  height: 64,
                  width: MediaQuery.sizeOf(context).width - 40,
                  style: glassButtonStyle,
                  onPressed: _isSaving ? null : _create,
                  child: _isSaving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          'Create',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                ),
                const SizedBox(height: 60),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: ScaffoldMessenger(
              key: _scaffoldMessengerKey,
              child: const Scaffold(
                backgroundColor: Colors.transparent,
                body: SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
