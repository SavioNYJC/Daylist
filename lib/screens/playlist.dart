import 'dart:async';

import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/components/day_completion_progress_bar.dart';
import 'package:daylist/components/event_progress_indicator.dart';
import 'package:daylist/components/event_location_picker.dart';
import 'package:daylist/components/floating_list_item.dart';
import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/screens/now_playing_view.dart';
import 'package:daylist/transitions/slide_up.dart';
import 'package:daylist/utils/add_content.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:daylist/utils/themes.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:daylist/components/app_icon.dart';

bool isEventOverdue(
  Map<String, dynamic> event, {
  required Set<String> completedEventIds,
  DateTime? now,
}) {
  final eventId = event['id'] as String;
  if (completedEventIds.contains(eventId)) return false;

  final endTime = DateTime.parse(event['end_time'] as String).toLocal();
  return !(now ?? DateTime.now()).isBefore(endTime);
}

class Playlist extends StatefulWidget {
  const Playlist({super.key, required this.playlistId});

  final String playlistId;

  @override
  State<Playlist> createState() => _PlaylistState();
}

class _PlaylistState extends State<Playlist> {
  List testingEventsList = [
    "Rise and shine",
    "Eat breakfast",
    "Travel to school",
    "School",
    "Eat lunch",
  ];

  final TextEditingController nameFieldController = TextEditingController();
  final TextEditingController dateFieldController = TextEditingController();
  final TextEditingController startTimeController = TextEditingController();
  final TextEditingController endTimeController = TextEditingController();
  final TextEditingController notesTextController = TextEditingController();
  final TextEditingController locationFieldController = TextEditingController();

  DateTime? _selectedEventDate;
  TimeOfDay? _selectedStartTime;
  TimeOfDay? _selectedEndTime;

  final supabase = Supabase.instance.client;
  late Future _eventsFuture;
  final Map<String, GlobalKey> _eventKeys = {};
  final Map<String, GlobalKey<FloatingListItemState>> _floatingItemKeys = {};
  final ScrollController _eventScrollController = ScrollController();
  Timer? _nowPlayingTimer;
  List<Map<String, dynamic>> _loadedEvents = [];
  List<Map<String, dynamic>>? _draftEventOrder;
  final Map<String, Duration> _draftEventDurations = {};
  DateTime? _draftOrderStartTime;
  String? _nowPlayingEventId;
  final Set<String> _completedEventIds = {};
  final Set<String> _pendingCompletionEventIds = {};
  bool _isEditingOrder = false;
  bool _isSavingOrder = false;

  final Set<String> _pendingDeleteEventIds = {};
  final Set<String> _collapsingEventIds = {};
  final Set<String> _removedEventIds = {};

  String? _floatingEventId;

  @override
  void dispose() {
    nameFieldController.dispose();
    dateFieldController.dispose();
    startTimeController.dispose();
    endTimeController.dispose();
    notesTextController.dispose();
    locationFieldController.dispose();
    _eventScrollController.dispose();
    _nowPlayingTimer?.cancel();
    super.dispose();
  }

  int? _playlistPositionForEvent(Map<String, dynamic> event) {
    final playlistItems = event['playlist_items'];
    if (playlistItems is! List) return null;

    for (final item in playlistItems) {
      if (item is! Map || item['playlist_id'] != widget.playlistId) continue;

      final position = item['position'];
      return position is num ? position.toInt() : null;
    }

    return null;
  }

  void _sortEventsByPlaylistPosition(List<Map<String, dynamic>> events) {
    events.sort((first, second) {
      final firstPosition = _playlistPositionForEvent(first);
      final secondPosition = _playlistPositionForEvent(second);
      if (firstPosition != null &&
          secondPosition != null &&
          firstPosition != secondPosition) {
        return firstPosition.compareTo(secondPosition);
      }

      final startTimeOrder = DateTime.parse(first['start_time'] as String)
          .compareTo(DateTime.parse(second['start_time'] as String));
      if (startTimeOrder != 0) return startTimeOrder;

      return (first['id'] as String).compareTo(second['id'] as String);
    });
  }

  int _nextPlaylistPosition() {
    var nextPosition = 0;
    for (final event in _loadedEvents) {
      if (_removedEventIds.contains(event['id'])) continue;
      final position = _playlistPositionForEvent(event);
      if (position != null && position >= nextPosition) {
        nextPosition = position + 1;
      }
    }
    return nextPosition;
  }

  String get _completionPreferencePrefix =>
      'completed_event_${widget.playlistId}_';

  Future<Set<String>> _loadCompletedEventIds() async {
    final preferences = await SharedPreferences.getInstance();
    final prefix = _completionPreferencePrefix;
    return preferences
        .getKeys()
        .where(
          (key) => key.startsWith(prefix) && preferences.getBool(key) == true,
        )
        .map((key) => key.substring(prefix.length))
        .toSet();
  }

  Future<bool> _toggleEventCompletion(String eventId) async {
    if (!_pendingCompletionEventIds.add(eventId)) {
      return _completedEventIds.contains(eventId);
    }
    final wasCompleted = _completedEventIds.contains(eventId);
    setState(() {});

    try {
      final preferences = await SharedPreferences.getInstance();
      final key = '$_completionPreferencePrefix$eventId';
      final saved = wasCompleted
          ? await preferences.remove(key)
          : await preferences.setBool(key, true);
      if (!saved) {
        throw StateError('Could not save event completion.');
      }

      if (mounted) {
        setState(() {
          if (wasCompleted) {
            _completedEventIds.remove(eventId);
          } else {
            _completedEventIds.add(eventId);
          }
        });
      }
      return !wasCompleted;
    } catch (error) {
      debugPrint('Updating event completion failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(userFacingError(error))));
      }
      return wasCompleted;
    } finally {
      _pendingCompletionEventIds.remove(eventId);
      if (mounted) setState(() {});
    }
  }

  bool _isEventCompleted(String eventId) =>
      _completedEventIds.contains(eventId);

  Future<void> _saveEventDetails(
    String eventId,
    String eventName,
    String? description,
  ) async {
    final updatedEvents = await supabase
        .from('events')
        .update({'event_name': eventName, 'description': description})
        .eq('id', eventId)
        .select('id');
    if (updatedEvents.length != 1) {
      throw StateError('Event details could not be saved.');
    }

    if (!mounted) return;
    setState(() {
      for (final event in _loadedEvents) {
        if (event['id'] == eventId) {
          event['event_name'] = eventName;
          event['description'] = description;
          break;
        }
      }
    });
  }

  Future _loadEvents() async {
    _nowPlayingTimer?.cancel();
    final playlist = await supabase
        .from("playlists")
        .select("date")
        .eq("id", widget.playlistId)
        .single();
    final playlistDate = DateTime.parse(playlist["date"] as String);

    setState(() {
      _selectedEventDate = DateTime(
        playlistDate.year,
        playlistDate.month,
        playlistDate.day,
      );
    });

    dateFieldController.text = DateFormat.yMMMd().format(playlistDate);

    final response = await supabase
        .from("events")
        .select(
          "id, user_id, event_name, description, location, start_time, end_time, created_at, icon_codePoint, playlist_items!inner(playlist_id, position, created_at)",
        )
        .eq("playlist_items.playlist_id", widget.playlistId)
        .order("start_time", ascending: true);

    final events = List<Map<String, dynamic>>.from(
      response.map((event) => Map<String, dynamic>.from(event as Map)),
    );
    final completedEventIds = await _loadCompletedEventIds();
    _completedEventIds
      ..clear()
      ..addAll(completedEventIds);
    _sortEventsByPlaylistPosition(events);
    _loadedEvents = events;
    if (mounted) {
      final selectedEvent = _eventForCurrentTime(
        _visibleNowPlayingEvents,
        DateTime.now(),
      );
      setState(() {
        _nowPlayingEventId = selectedEvent?['id'] as String?;
      });
      _scheduleNowPlayingUpdate();
    }
    return events;
  }

  List<Map<String, dynamic>> get _visibleNowPlayingEvents => _loadedEvents
      .where((event) => !_removedEventIds.contains(event['id']))
      .toList();

  Map<String, dynamic>? _eventForCurrentTime(
    List<Map<String, dynamic>> events,
    DateTime now,
  ) {
    for (final event in events) {
      final start = DateTime.parse(event['start_time'] as String).toLocal();
      final end = DateTime.parse(event['end_time'] as String).toLocal();
      if (!now.isBefore(start) && now.isBefore(end)) return event;
    }

    return null;
  }

  void _scheduleNowPlayingUpdate() {
    _nowPlayingTimer?.cancel();
    final now = DateTime.now();
    DateTime? nextBoundary;

    for (final event in _visibleNowPlayingEvents) {
      for (final value in [event['start_time'], event['end_time']]) {
        final boundary = DateTime.parse(value as String).toLocal();
        if (boundary.isAfter(now) &&
            (nextBoundary == null || boundary.isBefore(nextBoundary))) {
          nextBoundary = boundary;
        }
      }
    }

    if (nextBoundary == null) return;
    _nowPlayingTimer = Timer(nextBoundary.difference(now), () {
      if (!mounted) return;
      final selectedEvent = _eventForCurrentTime(
        _visibleNowPlayingEvents,
        DateTime.now(),
      );
      final selectedEventId = selectedEvent?['id'] as String?;
      if (_nowPlayingEventId != selectedEventId) {
        setState(() => _nowPlayingEventId = selectedEventId);
      }
      _scheduleNowPlayingUpdate();
    });
  }

  void _startEditingOrder() {
    if (_isSavingOrder || _loadedEvents.isEmpty) return;

    final events = _loadedEvents
        .where((event) => !_removedEventIds.contains(event['id']))
        .toList();
    if (events.isEmpty) return;

    setState(() {
      _draftEventOrder = events
          .map((event) => Map<String, dynamic>.of(event))
          .toList();
      _draftEventDurations
        ..clear()
        ..addEntries(
          events.map((event) {
            final start = DateTime.parse(event['start_time'] as String)
                .toLocal();
            final end = DateTime.parse(event['end_time'] as String).toLocal();
            return MapEntry(event['id'] as String, end.difference(start));
          }),
        );
      _draftOrderStartTime = DateTime.parse(
        events.first['start_time'] as String,
      ).toLocal();
      _isEditingOrder = true;
    });
  }

  void _reorderEvent(int oldIndex, int newIndex) {
    if (!_isEditingOrder || _isSavingOrder || _draftEventOrder == null) return;

    setState(() {
      final event = _draftEventOrder!.removeAt(oldIndex);
      _draftEventOrder!.insert(
        newIndex.clamp(0, _draftEventOrder!.length).toInt(),
        event,
      );

      // Rebuild from the durations captured when editing began so repeated
      // drags never use already-shifted times as their source values.
      var nextStart = _draftOrderStartTime!;
      for (final reorderedEvent in _draftEventOrder!) {
        final duration = _draftEventDurations[reorderedEvent['id'] as String]!;
        reorderedEvent['start_time'] = nextStart.toUtc().toIso8601String();
        nextStart = nextStart.add(duration);
        reorderedEvent['end_time'] = nextStart.toUtc().toIso8601String();
      }
    });
  }

  Widget _buildReorderHandle(
    BuildContext context,
    int index,
    String eventName,
  ) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return ReorderableDragStartListener(
      index: index,
      child: Semantics(
        button: true,
        label: 'Hold to move $eventName',
        // Opaque so the whole box, not just the 2px lines, starts a drag.
        child: Container(
          color: Colors.transparent,
          width: 72,
          height: 64,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 16, height: 2, color: color),
                const SizedBox(height: 3),
                Container(width: 16, height: 2, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveEventOrder() async {
    final events = _draftEventOrder;
    if (events == null || _isSavingOrder) return;

    setState(() => _isSavingOrder = true);
    try {
      for (var index = 0; index < events.length; index++) {
        final event = events[index];
        final eventId = event['id'] as String;
        final updatedEvents = await supabase
            .from('events')
            .update({
              'start_time': event['start_time'],
              'end_time': event['end_time'],
            })
            .eq('id', eventId)
            .select('id');
        if (updatedEvents.length != 1) {
          throw StateError('An event time could not be saved.');
        }

        final updatedRows = await supabase
            .from('playlist_items')
            .update({'position': index})
            .eq('playlist_id', widget.playlistId)
            .eq('event_id', eventId)
            .select('event_id');
        if (updatedRows.length != 1) {
          throw StateError('A playlist item could not be updated.');
        }
      }

      if (!mounted) return;
      setState(() {
        _loadedEvents = events
            .map((event) => Map<String, dynamic>.of(event))
            .toList();
        _isEditingOrder = false;
        _draftEventOrder = null;
        _draftEventDurations.clear();
        _draftOrderStartTime = null;
      });
      _refreshEvents();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Playlist order saved.')));
    } catch (error) {
      debugPrint('Saving playlist order failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Could not save playlist order. ${userFacingError(error)}',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _isSavingOrder = false);
    }
  }

  bool get _hasUnsavedOrder {
    final draft = _draftEventOrder;
    if (!_isEditingOrder || draft == null) return false;
    final original = _loadedEvents
        .where((event) => !_removedEventIds.contains(event['id']))
        .map((event) => event['id'])
        .toList();
    final current = draft.map((event) => event['id']).toList();
    return !listEquals(original, current);
  }

  Future<void> _confirmDiscardOrder() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'Your new event order has not been saved. Leave without saving?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    setState(() {
      _isEditingOrder = false;
      _draftEventOrder = null;
      _draftEventDurations.clear();
      _draftOrderStartTime = null;
    });
    Navigator.of(context).pop();
  }

  Map<String, dynamic>? _findNowPlayingEvent(List<dynamic> events) {
    for (final event in events) {
      if (event['id'] == _nowPlayingEventId) {
        return Map<String, dynamic>.from(event as Map);
      }
    }
    return null;
  }

  void _stepNowPlaying(int step) {
    final events = _loadedEvents
        .where((event) => !_removedEventIds.contains(event['id']))
        .toList();
    if (events.isEmpty) return;

    final currentIndex = events.indexWhere(
      (event) => event['id'] == _nowPlayingEventId,
    );
    final nextIndex = (currentIndex + step).clamp(0, events.length - 1);
    setState(() => _nowPlayingEventId = events[nextIndex]['id'] as String);
  }

  void _selectNowPlayingEvent(String eventId) {
    if (_nowPlayingEventId == eventId) return;
    setState(() => _nowPlayingEventId = eventId);
  }

  Future<void> _showNowPlayingEvent(String eventId) async {
    final eventContext = _eventKeys[eventId]?.currentContext;
    if (eventContext == null || !eventContext.mounted) return;
    await Scrollable.ensureVisible(
      eventContext,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      alignment: 0.25,
    );
  }

  void _refreshEvents() {
    setState(() {
      _eventsFuture = _loadEvents();
    });
  }

  Widget _buildAnimatedTime(BuildContext context, String time) {
    final key = ValueKey(time);
    // Odometer-style roll: new time rises in from below while the old one
    // rises out the top, so both move the same way instead of crossing.
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == key;
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(0, isIncoming ? 0.6 : -0.6),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: Text(
          time,
          key: key,
          // Fixed-width digits stop the row jittering as times change.
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ),
    );
  }

  void _setFloatingEvent(String eventId, bool isFloating) {
    if (!isFloating && _floatingEventId != eventId) return;

    final nextEventId = isFloating ? eventId : null;
    if (_floatingEventId == nextEventId) return;

    setState(() => _floatingEventId = nextEventId);
  }

  Future<void> _deleteEvent(String eventId) async {
    if (!_pendingDeleteEventIds.add(eventId)) return;

    _setFloatingEvent(eventId, false);

    try {
      await supabase
          .from('playlist_items')
          .delete()
          .eq('playlist_id', widget.playlistId)
          .eq('event_id', eventId);

      if (!mounted) return;
      setState(() => _collapsingEventIds.add(eventId));
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      setState(() {
        _collapsingEventIds.remove(eventId);
        _removedEventIds.add(eventId);
      });
    } catch (error) {
      debugPrint('Deleting playlist event failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(userFacingError(error))));
      }
    } finally {
      _pendingDeleteEventIds.remove(eventId);
    }
  }

  DateTime _dateTimeFor(DateTime date, TimeOfDay time) {
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    ).toUtc();
  }

  @override
  void initState() {
    super.initState();
    _eventsFuture = _loadEvents();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final scrollbarColor = isDarkMode ? daylistDarkBlue : daylistPastelBlue;

    return PopScope(
      canPop: !_hasUnsavedOrder && !_isSavingOrder,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSavingOrder) _confirmDiscardOrder();
      },
      child: Scaffold(
        appBar: CustomAppbar(
          title: "Today's playlist",
          subtitle: _selectedEventDate != null
              ? DateFormat("dd MMMM").format(_selectedEventDate!)
              : "Date error",
          action: LiquidGlassLens(
            child: IconButton(
              tooltip: _isEditingOrder
                  ? 'Save event order'
                  : 'Edit event order',
              onPressed:
                  _isSavingOrder || (!_isEditingOrder && _loadedEvents.isEmpty)
                  ? null
                  : _isEditingOrder
                  ? () => _saveEventOrder()
                  : _startEditingOrder,
              icon: _isSavingOrder
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : AppIcon(
                      _isEditingOrder ? Icons.check : Icons.edit,
                      color: _isEditingOrder
                          ? null
                          : Theme.of(context).colorScheme.onSurface,
                    ),
            ),
          ),
        ),
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: FutureBuilder(
          future: _eventsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}'));
            }

            final events = _loadedEvents;
            final visibleEvents = events
                .where((event) => !_removedEventIds.contains(event['id']))
                .toList();
            final displayedEvents = _isEditingOrder
                ? _draftEventOrder ?? visibleEvents
                : visibleEvents;
            final nowPlayingEvent = _findNowPlayingEvent(visibleEvents);
            final nowPlayingEventId = nowPlayingEvent?['id'] as String?;
            final nowPlayingHeroTag = nowPlayingEventId == null
                ? null
                : 'now-playing-card-$nowPlayingEventId';
            final nowPlayingEventNameHeroTag = nowPlayingEventId == null
                ? null
                : 'now-playing-card-event-name-$nowPlayingEventId';

            return SafeArea(
              bottom: false,
              child: Column(
                children: [
                  SizedBox(height: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: ScrollbarTheme(
                            data: ScrollbarThemeData(
                              thumbColor: WidgetStatePropertyAll(
                                scrollbarColor,
                              ),
                              thickness: const WidgetStatePropertyAll(10.0),
                              radius: const Radius.circular(12),
                            ),
                            child: ReorderableListView.builder(
                              scrollController: _eventScrollController,
                              buildDefaultDragHandles: false,
                              onReorderItem: _reorderEvent,
                              // The drag proxy is captured at drag start, so the
                              // lifted look must be applied here, not via setState.
                              proxyDecorator: (child, index, animation) {
                                final colors = Theme.of(context).colorScheme;
                                return AnimatedBuilder(
                                  animation: animation,
                                  child: child,
                                  builder: (context, child) {
                                    final t = Curves.easeOutCubic.transform(
                                      animation.value,
                                    );
                                    // Inset before scaling so the enlarged card
                                    // and its border stay inside the screen.
                                    return Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 14 * t,
                                      ),
                                      child: Transform.scale(
                                        scale: 1 + 0.04 * t,
                                        child: Material(
                                          color: Color.lerp(
                                            colors.surface,
                                            colors.primaryContainer,
                                            0.6 * t,
                                          ),
                                          elevation: 10 * t,
                                          shadowColor: colors.shadow,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            side: BorderSide(
                                              color: colors.primary.withValues(
                                                alpha: t,
                                              ),
                                              width: 1.5,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          // Collapse the item's trailing divider so
                                          // it isn't drawn inside the highlight.
                                          child: DividerTheme(
                                            data: const DividerThemeData(
                                              space: 0,
                                              thickness: 0,
                                              color: Colors.transparent,
                                            ),
                                            child: child!,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                              itemCount: displayedEvents.length,
                              itemBuilder: (context, index) {
                                final event = displayedEvents[index];
                                var startTime = DateTime.parse(
                                  event["start_time"] as String,
                                ).toLocal();
                                var formattedStartTime = DateFormat("HHmm")
                                    .format(startTime);

                                var endTime = DateTime.parse(
                                  event["end_time"] as String,
                                ).toLocal();
                                var formattedEndTime = DateFormat("HHmm")
                                    .format(endTime);

                                final eventId = event['id'] as String;
                                final listHeroTag = 'playlist-event-$eventId';
                                final floatingHeroTag =
                                    'floating-playlist-event-$eventId';
                                final floatingEventNameHeroTag =
                                    'floating-playlist-event-name-$eventId';
                                final listEventNameHeroTag =
                                    'playlist-event-name-$eventId';
                                final eventKey = _eventKeys.putIfAbsent(
                                  eventId,
                                  GlobalKey.new,
                                );
                                final floatingItemKey = _floatingItemKeys
                                    .putIfAbsent(
                                      eventId,
                                      GlobalKey<FloatingListItemState>.new,
                                    );

                                final iconCode = event["icon_codePoint"];
                                final eventIcon = eventIconForCodepoint(
                                  iconCode as int?,
                                );

                                final listItem = FloatingListItem(
                                  key: floatingItemKey,
                                  enabled: !_isEditingOrder,
                                  onFloatingChanged: (isFloating) {
                                    _setFloatingEvent(eventId, isFloating);
                                  },
                                  bottomMenu: LiquidGlassLens(
                                    style: opaqueCardStyleFor(context),
                                    child: Padding(
                                      padding: EdgeInsets.all(16),
                                      child: IntrinsicWidth(
                                        child: Column(
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  onPressed: () {
                                                    _toggleEventCompletion(
                                                      eventId,
                                                    );
                                                  },
                                                  icon: AppIcon(
                                                    _isEventCompleted(eventId)
                                                        ? Icons.refresh
                                                        : Icons.check_outlined,
                                                    size: 34,
                                                  ),
                                                ),
                                                SizedBox(width: 20),
                                                IconButton(
                                                  onPressed: () {
                                                    floatingItemKey.currentState
                                                        ?.fadeOut();
                                                    var navigator =
                                                        Navigator.of(context);
                                                    navigator.push(
                                                      slideUpRoute(
                                                        NowPlayingView(
                                                          events: visibleEvents,
                                                          initialEventId:
                                                              eventId,
                                                          completedEventIds:
                                                              _completedEventIds,
                                                          onToggleCompletion:
                                                              _toggleEventCompletion,
                                                          onSaveEventDetails:
                                                              _saveEventDetails,
                                                          onEventSelected:
                                                              _selectNowPlayingEvent,
                                                          startTime: startTime,
                                                          endTime: endTime,
                                                          isEditing: true,
                                                          heroTag:
                                                              floatingHeroTag,
                                                          eventNameHeroTag:
                                                              floatingEventNameHeroTag,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  icon: AppIcon(
                                                    Icons.edit,
                                                    size: 30,
                                                  ),
                                                ),
                                                SizedBox(width: 20),
                                                IconButton(
                                                  onPressed: () =>
                                                      _deleteEvent(eventId),
                                                  icon: AppIcon(
                                                    Icons.delete,
                                                    size: 30,
                                                    color: Color(0xffff3b30),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            SizedBox(height: 10),
                                            Divider(
                                              thickness: 1,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .outlineVariant,
                                            ),
                                            if (event["description"] !=
                                                null) ...[
                                              SizedBox(height: 10),
                                              ConstrainedBox(
                                                constraints: BoxConstraints(
                                                  maxWidth:
                                                      MediaQuery.of(context)
                                                          .size
                                                          .width *
                                                      0.5,
                                                ),
                                                child: Text(
                                                  event["description"]
                                                      as String,
                                                  softWrap: true,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  floatingChild: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: Hero(
                                          tag: floatingHeroTag,
                                          child: LiquidGlassLens(
                                            style: opaqueCardStyleFor(context),
                                            child: Container(
                                              color: _isEventCompleted(eventId)
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .secondaryContainer
                                                  : isEventOverdue(
                                                      event,
                                                      completedEventIds:
                                                          _completedEventIds,
                                                    )
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .tertiaryContainer
                                                  : Colors.transparent,
                                              child: const SizedBox.expand(),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: ListTile(
                                            title: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                AppIcon(eventIcon, size: 26),
                                                SizedBox(width: 16),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Hero(
                                                        tag:
                                                            floatingEventNameHeroTag,
                                                        child: Text(
                                                          event["event_name"]
                                                              as String,
                                                          style: Theme.of(
                                                            context,
                                                          ).textTheme.headlineSmall!
                                                              .apply(
                                                                fontSizeDelta: -1,
                                                              ),
                                                        ),
                                                      ),
                                                      if (event["location"] !=
                                                          null) ...[
                                                        SizedBox(height: 4),
                                                        Row(
                                                          children: [
                                                            AppIcon(
                                                              Icons.location_on,
                                                              size: 30,
                                                            ),
                                                            SizedBox(width: 4),
                                                            Expanded(
                                                              child: Text(
                                                                event["location"]
                                                                    as String,
                                                                softWrap: true,
                                                                style: Theme.of(
                                                                  context,
                                                                ).textTheme.bodySmall,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        SizedBox(height: 10),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            subtitle: EventProgressIndicator(
                                              startTime: startTime,
                                              endTime: endTime,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: Hero(
                                          tag: listHeroTag,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              color: _isEventCompleted(eventId)
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .secondaryContainer
                                                  : isEventOverdue(
                                                      event,
                                                      completedEventIds:
                                                          _completedEventIds,
                                                    )
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .tertiaryContainer
                                                  : Colors.transparent,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: ListTile(
                                            onTap: _isEditingOrder
                                                ? null
                                                : () {
                                                    var navigator =
                                                        Navigator.of(context);
                                                    navigator.push(
                                                      slideUpRoute(
                                                        NowPlayingView(
                                                          events: visibleEvents,
                                                          initialEventId:
                                                              eventId,
                                                          completedEventIds:
                                                              _completedEventIds,
                                                          onToggleCompletion:
                                                              _toggleEventCompletion,
                                                          onSaveEventDetails:
                                                              _saveEventDetails,
                                                          onEventSelected:
                                                              _selectNowPlayingEvent,
                                                          startTime: startTime,
                                                          endTime: endTime,
                                                          isEditing: false,
                                                          heroTag: listHeroTag,
                                                          eventNameHeroTag:
                                                              listEventNameHeroTag,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                            title: Hero(
                                              tag: listEventNameHeroTag,
                                              child: Text(
                                                event["event_name"] as String,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .headlineSmall!
                                                    .apply(fontSizeDelta: -1),
                                              ),
                                            ),
                                            leading: Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    0,
                                                    8,
                                                    8,
                                                    8,
                                                  ),
                                              child: AppIcon(
                                                _isEventCompleted(eventId)
                                                    ? Icons.check
                                                    : eventIcon,
                                                size: 30,
                                              ),
                                            ),
                                            trailing: _isEditingOrder
                                                ? _buildReorderHandle(
                                                    context,
                                                    index,
                                                    event["event_name"]
                                                        as String,
                                                  )
                                                : null,
                                            subtitle: Row(
                                              children: [
                                                _buildAnimatedTime(
                                                  context,
                                                  formattedStartTime,
                                                ),
                                                SizedBox(width: 6),
                                                SizedBox(
                                                  width: 10,
                                                  child: Divider(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .outline,
                                                    thickness: 1,
                                                  ),
                                                ),
                                                SizedBox(width: 6),
                                                _buildAnimatedTime(
                                                  context,
                                                  formattedEndTime,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                return Column(
                                  key: ValueKey(eventId),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    KeyedSubtree(
                                      key: eventKey,
                                      child: AnimatedSize(
                                        alignment: Alignment.topCenter,
                                        duration: const Duration(
                                          milliseconds: 250,
                                        ),
                                        curve: Curves.easeInOut,
                                        child:
                                            _collapsingEventIds.contains(
                                              eventId,
                                            )
                                            ? const SizedBox.shrink()
                                            : listItem,
                                      ),
                                    ),
                                    // Themed (M3 default: 1px outlineVariant) so the
                                    // drag proxy can collapse it via DividerTheme.
                                    if (index < displayedEvents.length - 1)
                                      const Divider(),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          width: _isEditingOrder ? 0 : 72,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            minWidth: 72,
                            maxWidth: 72,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: AnimatedSlide(
                                offset: _isEditingOrder
                                    ? const Offset(1, 0)
                                    : Offset.zero,
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeInOut,
                                child: Padding(
                                  padding: _isEditingOrder
                                      ? const EdgeInsets.only(bottom: 40)
                                      : const EdgeInsets.only(bottom: 20),
                                  child: DayCompletionProgressBar(
                                    events: visibleEvents,
                                    completedEventIds: _completedEventIds,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSize(
                    alignment: Alignment.topCenter,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOut,
                    child: _isEditingOrder
                        ? const SizedBox.shrink()
                        : AnimatedSlide(
                            offset: _floatingEventId == null
                                ? Offset.zero
                                : const Offset(0, 0.6),
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeInOut,
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Spacer(),
                                    LiquidGlassButton(
                                      height: 72,
                                      style: glassButtonStyle,
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 20,
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            AppIcon(Icons.add, size: 30),
                                            SizedBox(width: 10),
                                            Text(
                                              "New",
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .displayMedium,
                                            ),
                                          ],
                                        ),
                                      ),
                                      onPressed: () {
                                        showModalBottomSheet(
                                          backgroundColor: Theme.of(context)
                                              .colorScheme
                                              .surface,
                                          context: context,
                                          isScrollControlled: true,
                                          builder: (context) {
                                            var selectedEventIcon = Icons.build;

                                            return AnimatedPadding(
                                              duration: const Duration(
                                                milliseconds: 200,
                                              ),
                                              padding: EdgeInsets.fromLTRB(
                                                10,
                                                10,
                                                10,
                                                MediaQuery.viewInsetsOf(context)
                                                    .bottom,
                                              ),
                                              child: SingleChildScrollView(
                                                child: Column(
                                                  children: [
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.all(
                                                            16,
                                                          ),
                                                      child: Text(
                                                        "Create new event",
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .headlineMedium,
                                                      ),
                                                    ),
                                                    SizedBox(height: 10),
                                                    Row(
                                                      children: [
                                                        StatefulBuilder(
                                                          builder: (context, setModalState) {
                                                            return SizedBox(
                                                              width: 56,
                                                              height: 56,
                                                              child: IconButton(
                                                                tooltip: "Choose event icon",
                                                                style: IconButton.styleFrom(
                                                                  foregroundColor:
                                                                      Theme.of(
                                                                        context,
                                                                      ).colorScheme.onSurface,
                                                                  side: BorderSide(
                                                                    color: Theme.of(
                                                                      context,
                                                                    ).colorScheme.outline,
                                                                  ),
                                                                  shape: RoundedRectangleBorder(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          20,
                                                                        ),
                                                                  ),
                                                                ),
                                                                onPressed: () async {
                                                                  final icon = await showModalBottomSheet<IconData>(
                                                                    context:
                                                                        context,
                                                                    backgroundColor:
                                                                        Theme.of(
                                                                          context,
                                                                        ).colorScheme.surface,
                                                                    isScrollControlled:
                                                                        true,
                                                                    builder: (pickerContext) {
                                                                      return SafeArea(
                                                                        child: Padding(
                                                                          padding: const EdgeInsets.all(
                                                                            16,
                                                                          ),
                                                                          child: GridView.count(
                                                                            crossAxisCount:
                                                                                5,
                                                                            shrinkWrap:
                                                                                true,
                                                                            mainAxisSpacing:
                                                                                8,
                                                                            crossAxisSpacing:
                                                                                8,
                                                                            children: availableEventIcons.map((
                                                                              icon,
                                                                            ) {
                                                                              return IconButton(
                                                                                tooltip: "Select icon",
                                                                                style: IconButton.styleFrom(
                                                                                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                                                                                  side: BorderSide(color: Theme.of(context).colorScheme.outline),
                                                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                                                ),
                                                                                onPressed: () => Navigator.of(pickerContext).pop(icon),
                                                                                icon: AppIcon(icon),
                                                                              );
                                                                            }).toList(),
                                                                          ),
                                                                        ),
                                                                      );
                                                                    },
                                                                  );

                                                                  if (icon !=
                                                                      null) {
                                                                    setModalState(() {
                                                                      selectedEventIcon =
                                                                          icon;
                                                                    });
                                                                  }
                                                                },
                                                                icon: AppIcon(
                                                                  selectedEventIcon,
                                                                ),
                                                              ),
                                                            );
                                                          },
                                                        ),
                                                        SizedBox(width: 10),
                                                        Expanded(
                                                          child: TextField(
                                                            controller:
                                                                nameFieldController,
                                                            decoration: InputDecoration(
                                                              hintText: "Name",
                                                              border: OutlineInputBorder(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      20,
                                                                    ),
                                                                borderSide: BorderSide(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.outline,
                                                                ),
                                                              ),
                                                              focusedBorder: OutlineInputBorder(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      20,
                                                                    ),
                                                                borderSide: BorderSide(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.primary,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),

                                                    SizedBox(height: 10),
                                                    TextField(
                                                      controller:
                                                          dateFieldController,
                                                      readOnly: true,
                                                      onTap: () async {
                                                        final localizations =
                                                            MaterialLocalizations.of(
                                                              context,
                                                            );
                                                        final pickedDate =
                                                            await showDatePicker(
                                                              context: context,
                                                              initialDate:
                                                                  _selectedEventDate ??
                                                                  DateTime.now(),
                                                              firstDate:
                                                                  DateTime(
                                                                    2000,
                                                                  ),
                                                              lastDate:
                                                                  DateTime(
                                                                    2100,
                                                                  ),
                                                            );

                                                        if (pickedDate !=
                                                            null) {
                                                          _selectedEventDate =
                                                              DateTime(
                                                                pickedDate.year,
                                                                pickedDate
                                                                    .month,
                                                                pickedDate.day,
                                                              );
                                                          dateFieldController
                                                              .text = localizations
                                                              .formatMediumDate(
                                                                pickedDate,
                                                              );
                                                        }
                                                      },
                                                      decoration: InputDecoration(
                                                        hintText: "Date",
                                                        suffixIcon: AppIcon(
                                                          Icons.calendar_today,
                                                        ),
                                                        border: OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          borderSide: BorderSide(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .outline,
                                                          ),
                                                        ),
                                                        focusedBorder: OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          borderSide: BorderSide(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .primary,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(height: 10),
                                                    Row(
                                                      children: [
                                                        SizedBox(
                                                          width:
                                                              MediaQuery.of(
                                                                    context,
                                                                  ).size.width /
                                                                  2 -
                                                              20,
                                                          child: TextField(
                                                            controller:
                                                                startTimeController,
                                                            readOnly: true,
                                                            onTap: () async {
                                                              final localizations =
                                                                  MaterialLocalizations.of(
                                                                    context,
                                                                  );
                                                              final pickedTime =
                                                                  await showTimePicker(
                                                                    context:
                                                                        context,
                                                                    initialTime:
                                                                        _selectedStartTime ??
                                                                        TimeOfDay.now(),
                                                                  );

                                                              if (pickedTime !=
                                                                  null) {
                                                                _selectedStartTime =
                                                                    pickedTime;
                                                                startTimeController
                                                                    .text = localizations
                                                                    .formatTimeOfDay(
                                                                      pickedTime,
                                                                    );
                                                              }
                                                            },
                                                            decoration: InputDecoration(
                                                              hintText:
                                                                  "Start Time",
                                                              suffixIcon: AppIcon(
                                                                Icons
                                                                    .access_time,
                                                              ),
                                                              border: OutlineInputBorder(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      20,
                                                                    ),
                                                                borderSide: BorderSide(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.outline,
                                                                ),
                                                              ),
                                                              focusedBorder: OutlineInputBorder(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      20,
                                                                    ),
                                                                borderSide: BorderSide(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.primary,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        Spacer(),
                                                        SizedBox(
                                                          width:
                                                              MediaQuery.of(
                                                                    context,
                                                                  ).size.width /
                                                                  2 -
                                                              20,
                                                          child: TextField(
                                                            controller:
                                                                endTimeController,
                                                            readOnly: true,
                                                            onTap: () async {
                                                              final localizations =
                                                                  MaterialLocalizations.of(
                                                                    context,
                                                                  );
                                                              final pickedTime =
                                                                  await showTimePicker(
                                                                    context:
                                                                        context,
                                                                    initialTime:
                                                                        _selectedEndTime ??
                                                                        TimeOfDay.now(),
                                                                  );

                                                              if (pickedTime !=
                                                                  null) {
                                                                _selectedEndTime =
                                                                    pickedTime;
                                                                endTimeController
                                                                    .text = localizations
                                                                    .formatTimeOfDay(
                                                                      pickedTime,
                                                                    );
                                                              }
                                                            },
                                                            decoration: InputDecoration(
                                                              hintText:
                                                                  "End Time",
                                                              suffixIcon: AppIcon(
                                                                Icons
                                                                    .access_time,
                                                              ),
                                                              border: OutlineInputBorder(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      20,
                                                                    ),
                                                                borderSide: BorderSide(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.outline,
                                                                ),
                                                              ),
                                                              focusedBorder: OutlineInputBorder(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      20,
                                                                    ),
                                                                borderSide: BorderSide(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.primary,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    SizedBox(height: 10),
                                                    TextField(
                                                      controller:
                                                          locationFieldController,
                                                      readOnly: true,
                                                      onTap: () async {
                                                        final location =
                                                            await showEventLocationPicker(
                                                              context,
                                                            );
                                                        if (!mounted ||
                                                            location == null) {
                                                          return;
                                                        }
                                                        locationFieldController
                                                                .text =
                                                            location;
                                                      },
                                                      decoration: InputDecoration(
                                                        hintText: "Location",
                                                        suffixIcon: AppIcon(
                                                          Icons.location_on,
                                                        ),
                                                        border: OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          borderSide: BorderSide(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .outline,
                                                          ),
                                                        ),
                                                        focusedBorder: OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          borderSide: BorderSide(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .primary,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(height: 10),
                                                    TextField(
                                                      controller:
                                                          notesTextController,
                                                      maxLines: 6,
                                                      minLines: 3,
                                                      decoration: InputDecoration(
                                                        hintText:
                                                            "Add notes...",
                                                        border: OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          borderSide: BorderSide(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .outline,
                                                          ),
                                                        ),
                                                        focusedBorder: OutlineInputBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          borderSide: BorderSide(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .primary,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(height: 20),
                                                    LiquidGlassButton(
                                                      height: 64,
                                                      width:
                                                          MediaQuery.of(context)
                                                              .size
                                                              .width -
                                                          40,
                                                      style: glassButtonStyle,
                                                      child: Text(
                                                        "Create",
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .titleMedium,
                                                      ),
                                                      onPressed: () async {
                                                        var navigator =
                                                            Navigator.of(
                                                              context,
                                                            );
                                                        final user = supabase
                                                            .auth
                                                            .currentUser;
                                                        final eventDate =
                                                            _selectedEventDate;
                                                        final startTime =
                                                            _selectedStartTime;
                                                        final endTime =
                                                            _selectedEndTime;
                                                        final missingFields = <String>[
                                                          if (nameFieldController
                                                              .text
                                                              .trim()
                                                              .isEmpty)
                                                            'Name',
                                                          if (eventDate ==
                                                                  null ||
                                                              dateFieldController
                                                                  .text
                                                                  .trim()
                                                                  .isEmpty)
                                                            'Date',
                                                          if (startTime ==
                                                                  null ||
                                                              startTimeController
                                                                  .text
                                                                  .trim()
                                                                  .isEmpty)
                                                            'Start Time',
                                                          if (endTime == null ||
                                                              endTimeController
                                                                  .text
                                                                  .trim()
                                                                  .isEmpty)
                                                            'End Time',
                                                        ];

                                                        // Create event and store in database
                                                        if (missingFields
                                                            .isNotEmpty) {
                                                          await showDialog<
                                                            void
                                                          >(
                                                            context: context,
                                                            builder: (dialogContext) => AlertDialog(
                                                              title: const Text(
                                                                'Missing required fields',
                                                              ),
                                                              content: Text(
                                                                'Please complete: ${missingFields.join(', ')}.',
                                                              ),
                                                              actions: [
                                                                TextButton(
                                                                  onPressed: () =>
                                                                      Navigator.of(
                                                                        dialogContext,
                                                                      ).pop(),
                                                                  child:
                                                                      const Text(
                                                                        'OK',
                                                                      ),
                                                                ),
                                                              ],
                                                            ),
                                                          );
                                                          return;
                                                        }

                                                        if (user == null) {
                                                          throw StateError(
                                                            'You must be signed in to create an event',
                                                          );
                                                        }

                                                        await addEventData(
                                                          eventName:
                                                              nameFieldController
                                                                  .text,
                                                          description:
                                                              notesTextController
                                                                  .text
                                                                  .trim()
                                                                  .isEmpty
                                                              ? null
                                                              : notesTextController
                                                                    .text
                                                                    .trim(),
                                                          location:
                                                              locationFieldController
                                                                  .text
                                                                  .trim()
                                                                  .isEmpty
                                                              ? null
                                                              : locationFieldController
                                                                    .text
                                                                    .trim(),
                                                          startTime:
                                                              _dateTimeFor(
                                                                eventDate!,
                                                                startTime!,
                                                              ),
                                                          endTime: _dateTimeFor(
                                                            eventDate,
                                                            endTime!,
                                                          ),
                                                          iconCodepoint:
                                                              selectedEventIcon
                                                                  .codePoint,
                                                          playlistId:
                                                              widget.playlistId,
                                                          position:
                                                              _nextPlaylistPosition(),
                                                        );

                                                        if (!mounted) return;
                                                        _selectedStartTime =
                                                            null;
                                                        _selectedEndTime = null;
                                                        selectedEventIcon =
                                                            Icons.build;
                                                        locationFieldController
                                                            .clear();
                                                        _refreshEvents();
                                                        navigator.pop();

                                                        nameFieldController
                                                                .text =
                                                            "";
                                                        endTimeController.text =
                                                            "";
                                                        startTimeController
                                                                .text =
                                                            "";
                                                        notesTextController
                                                                .text =
                                                            "";
                                                      },
                                                    ),
                                                    SizedBox(height: 60),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                    SizedBox(width: 20),
                                  ],
                                ),
                                SizedBox(height: 10),
                                NowPlayingCard(
                                  heroTag: nowPlayingHeroTag,
                                  eventNameHeroTag: nowPlayingEventNameHeroTag,
                                  eventName:
                                      nowPlayingEvent?['event_name'] as String?,
                                  eventIcon: nowPlayingEvent == null
                                      ? null
                                      : eventIconForCodepoint(
                                          nowPlayingEvent['icon_codePoint']
                                              as int?,
                                        ),
                                  startTime: nowPlayingEvent == null
                                      ? null
                                      : DateTime.parse(
                                          nowPlayingEvent['start_time']
                                              as String,
                                        ).toLocal(),
                                  endTime: nowPlayingEvent == null
                                      ? null
                                      : DateTime.parse(
                                          nowPlayingEvent['end_time'] as String,
                                        ).toLocal(),
                                  onPrevious: visibleEvents.length > 1
                                      ? () => _stepNowPlaying(-1)
                                      : null,
                                  onNext: visibleEvents.length > 1
                                      ? () => _stepNowPlaying(1)
                                      : null,
                                  onOpenEvent: nowPlayingEvent == null
                                      ? null
                                      : () => _showNowPlayingEvent(
                                          nowPlayingEvent['id'] as String,
                                        ),
                                  onTap: nowPlayingEvent == null
                                      ? null
                                      : () {
                                          var navigator = Navigator.of(context);
                                          final eventId =
                                              nowPlayingEvent['id'] as String;
                                          navigator.push(
                                            slideUpRoute(
                                              NowPlayingView(
                                                events: visibleEvents,
                                                initialEventId: eventId,
                                                completedEventIds:
                                                    _completedEventIds,
                                                onToggleCompletion:
                                                    _toggleEventCompletion,
                                                onSaveEventDetails:
                                                    _saveEventDetails,
                                                onEventSelected:
                                                    _selectNowPlayingEvent,
                                                startTime: DateTime.parse(
                                                  nowPlayingEvent['start_time']
                                                      as String,
                                                ).toLocal(),
                                                endTime: DateTime.parse(
                                                  nowPlayingEvent['end_time']
                                                      as String,
                                                ).toLocal(),
                                                isEditing: false,
                                                heroTag:
                                                    'now-playing-card-$eventId',
                                                eventNameHeroTag:
                                                    'now-playing-card-event-name-$eventId',
                                              ),
                                            ),
                                          );
                                        },
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
