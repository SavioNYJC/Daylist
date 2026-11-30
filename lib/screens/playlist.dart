import 'package:daylist/components/customappbar.dart';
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
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  List<Map<String, dynamic>> _loadedEvents = [];
  String? _nowPlayingEventId;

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
    super.dispose();
  }

  Future _loadEvents() async {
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

    final events = await supabase
        .from("events")
        .select(
          "id, user_id, event_name, description, location, start_time, end_time, created_at, icon_codePoint, playlist_items!inner(playlist_id, position, created_at)",
        )
        .eq("playlist_items.playlist_id", widget.playlistId)
        .order("start_time", ascending: true);

    _loadedEvents = List<Map<String, dynamic>>.from(events);
    if (mounted && _loadedEvents.isNotEmpty) {
      final now = DateTime.now();
      Map<String, dynamic>? selectedEvent;
      for (final event in _loadedEvents) {
        final start = DateTime.parse(event['start_time'] as String).toLocal();
        final end = DateTime.parse(event['end_time'] as String).toLocal();
        if (!now.isBefore(start) && now.isBefore(end)) {
          selectedEvent = event;
          break;
        }
      }
      selectedEvent ??= _loadedEvents.firstWhere(
        (event) =>
            DateTime.parse(event['start_time'] as String)
                .toLocal()
                .isAfter(now),
        orElse: () => _loadedEvents.first,
      );
      setState(() => _nowPlayingEventId = selectedEvent!['id'] as String);
    } else if (mounted) {
      setState(() => _nowPlayingEventId = null);
    }
    return events;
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
    return Scaffold(
      appBar: CustomAppbar(
        title: "Today's playlist",
        subtitle: _selectedEventDate != null
            ? DateFormat("dd MMMM").format(_selectedEventDate!)
            : "Date error",
      ),
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: FutureBuilder(
        future: _eventsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final events = snapshot.data ?? ["Error"];
          final visibleEvents = events
              .where((event) => !_removedEventIds.contains(event['id']))
              .toList();
          final nowPlayingEvent = _findNowPlayingEvent(visibleEvents);

          return Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    SizedBox(height: 10),
                    Expanded(
                      child: ListView.separated(
                        itemBuilder: (context, index) {
                          var startTime = DateTime.parse(
                            visibleEvents[index]["start_time"],
                          ).toLocal();
                          var formattedStartTime = DateFormat("HHmm")
                              .format(startTime);

                          var endTime = DateTime.parse(
                            visibleEvents[index]["end_time"],
                          ).toLocal();
                          var formattedEndTime = DateFormat("HHmm")
                              .format(endTime);

                          final eventId = visibleEvents[index]['id'] as String;
                          final eventKey = _eventKeys.putIfAbsent(
                            eventId,
                            GlobalKey.new,
                          );

                          final iconCode =
                              visibleEvents[index]["icon_codePoint"];
                          final eventIcon = eventIconForCodepoint(
                            iconCode as int?,
                          );

                          final listItem = FloatingListItem(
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
                                            onPressed: () {},
                                            icon: Icon(
                                              Icons.skip_next,
                                              size: 38,
                                              color: Color(0xff475fab),
                                            ),
                                          ),
                                          SizedBox(width: 20),
                                          IconButton(
                                            onPressed: () {},
                                            icon: Icon(
                                              Icons.add,
                                              size: 38,
                                              color: Color(0xff475fab),
                                            ),
                                          ),
                                          SizedBox(width: 20),
                                          IconButton(
                                            onPressed: () =>
                                                _deleteEvent(eventId),
                                            icon: Icon(
                                              Icons.delete,
                                              size: 38,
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
                                      if (visibleEvents[index]["description"] !=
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
                                            visibleEvents[index]["description"],
                                            softWrap: true,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            floatingChild: LiquidGlassLens(
                              style: opaqueCardStyleFor(context),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: ListTile(
                                  title: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        visibleEvents[index]["event_name"],
                                        style: Theme.of(context)
                                            .textTheme
                                            .displayMedium!
                                            .apply(fontWeightDelta: 1),
                                      ),
                                      SizedBox(height: 4),
                                      Divider(
                                        thickness: 1,
                                        color: Color(0xff6d6d6d),
                                      ),
                                      SizedBox(height: 4),
                                      if (events[index]["location"] !=
                                          null) ...[
                                        Row(
                                          children: [
                                            Icon(Icons.location_on, size: 30),
                                            SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                events[index]["location"],
                                                softWrap: true,
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: 10),
                                      ],
                                    ],
                                  ),
                                  leading: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      0,
                                      8,
                                      8,
                                      8,
                                    ),
                                    child: Icon(
                                      eventIcon,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      size: 30,
                                    ),
                                  ),
                                  trailing: SizedBox(
                                    height: 60,
                                    width: 60,
                                    child: LiquidGlassLens(
                                      style: opaqueCardStyleFor(context),
                                      child: IconButton(
                                        onPressed: () {
                                          // Run edit action
                                        },
                                        icon: Icon(Icons.edit, size: 30),
                                      ),
                                    ),
                                  ),
                                  subtitle: EventProgressIndicator(
                                    startTime: startTime,
                                    endTime: endTime,
                                  ),
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: ListTile(
                                onTap: () {
                                  var navigator = Navigator.of(context);
                                  navigator.push(
                                    slideUpRoute(
                                      NowPlayingView(
                                        eventTitle:
                                            visibleEvents[index]["event_name"],
                                        eventIcon: Icon(
                                          eventIcon,
                                          color: Color(0xff6d6d6d),
                                          size: 80,
                                        ),
                                        eventLocation:
                                            visibleEvents[index]["location"],
                                        notesText:
                                            visibleEvents[index]["description"],
                                      ),
                                    ),
                                  );
                                },
                                title: Text(
                                  visibleEvents[index]["event_name"],
                                  style: Theme.of(context)
                                      .textTheme
                                      .displayMedium!
                                      .apply(fontWeightDelta: 1),
                                ),
                                leading: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    0,
                                    8,
                                    8,
                                    8,
                                  ),
                                  child: Icon(
                                    eventIcon,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                    size: 30,
                                  ),
                                ),
                                subtitle: Row(
                                  children: [
                                    Text(
                                      formattedStartTime,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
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
                                    Text(
                                      formattedEndTime,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                          return AnimatedSize(
                            key: eventKey,
                            alignment: Alignment.topCenter,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                            child: _collapsingEventIds.contains(eventId)
                                ? const SizedBox.shrink()
                                : listItem,
                          );
                        },
                        itemCount: visibleEvents.length,
                        separatorBuilder: (context, index) {
                          return Divider(
                            thickness: 1,
                            color: Theme.of(context).colorScheme.outlineVariant,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  Spacer(),
                  AnimatedSlide(
                    offset: _floatingEventId == null
                        ? Offset.zero
                        : Offset(0, 0.6),
                    duration: Duration(milliseconds: 400),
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
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.add,
                                      color: const Color.fromARGB(
                                        255,
                                        98,
                                        96,
                                        96,
                                      ),
                                      size: 30,
                                    ),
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
                                        MediaQuery.viewInsetsOf(context).bottom,
                                      ),
                                      child: SingleChildScrollView(
                                        child: Column(
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.all(16),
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
                                                        tooltip:
                                                            "Choose event icon",
                                                        style: IconButton.styleFrom(
                                                          foregroundColor:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .onSurface,
                                                          side: BorderSide(
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .outline,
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
                                                            context: context,
                                                            backgroundColor:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .surface,
                                                            isScrollControlled:
                                                                true,
                                                            builder: (pickerContext) {
                                                              return SafeArea(
                                                                child: Padding(
                                                                  padding:
                                                                      const EdgeInsets.all(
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
                                                                          foregroundColor: Theme.of(
                                                                            context,
                                                                          ).colorScheme.onSurface,
                                                                          side: BorderSide(
                                                                            color: Theme.of(
                                                                              context,
                                                                            ).colorScheme.outline,
                                                                          ),
                                                                          shape: RoundedRectangleBorder(
                                                                            borderRadius: BorderRadius.circular(
                                                                              16,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        onPressed: () => Navigator.of(
                                                                          pickerContext,
                                                                        ).pop(icon),
                                                                        icon: Icon(
                                                                          icon,
                                                                        ),
                                                                      );
                                                                    }).toList(),
                                                                  ),
                                                                ),
                                                              );
                                                            },
                                                          );

                                                          if (icon != null) {
                                                            setModalState(() {
                                                              selectedEventIcon =
                                                                  icon;
                                                            });
                                                          }
                                                        },
                                                        icon: Icon(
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
                                              controller: dateFieldController,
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
                                                      firstDate: DateTime(2000),
                                                      lastDate: DateTime(2100),
                                                    );

                                                if (pickedDate != null) {
                                                  _selectedEventDate = DateTime(
                                                    pickedDate.year,
                                                    pickedDate.month,
                                                    pickedDate.day,
                                                  );
                                                  dateFieldController.text =
                                                      localizations
                                                          .formatMediumDate(
                                                            pickedDate,
                                                          );
                                                }
                                              },
                                              decoration: InputDecoration(
                                                hintText: "Date",
                                                suffixIcon: Icon(
                                                  Icons.calendar_today,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  borderSide: BorderSide(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .outline,
                                                  ),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            20,
                                                          ),
                                                      borderSide: BorderSide(
                                                        color: Theme.of(context)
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
                                                      MediaQuery.of(context)
                                                              .size
                                                              .width /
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
                                                            context: context,
                                                            initialTime:
                                                                _selectedStartTime ??
                                                                TimeOfDay.now(),
                                                          );

                                                      if (pickedTime != null) {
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
                                                      hintText: "Start Time",
                                                      suffixIcon: Icon(
                                                        Icons.access_time,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant,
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
                                                      MediaQuery.of(context)
                                                              .size
                                                              .width /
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
                                                            context: context,
                                                            initialTime:
                                                                _selectedEndTime ??
                                                                TimeOfDay.now(),
                                                          );

                                                      if (pickedTime != null) {
                                                        _selectedEndTime =
                                                            pickedTime;
                                                        endTimeController.text =
                                                            localizations
                                                                .formatTimeOfDay(
                                                                  pickedTime,
                                                                );
                                                      }
                                                    },
                                                    decoration: InputDecoration(
                                                      hintText: "End Time",
                                                      suffixIcon: Icon(
                                                        Icons.access_time,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant,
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
                                                locationFieldController.text =
                                                    location;
                                              },
                                              decoration: InputDecoration(
                                                hintText: "Location",
                                                suffixIcon: Icon(
                                                  Icons.location_on,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  borderSide: BorderSide(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .outline,
                                                  ),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            20,
                                                          ),
                                                      borderSide: BorderSide(
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .primary,
                                                      ),
                                                    ),
                                              ),
                                            ),
                                            SizedBox(height: 10),
                                            TextField(
                                              controller: notesTextController,
                                              maxLines: 6,
                                              minLines: 3,
                                              decoration: InputDecoration(
                                                hintText: "Add notes...",
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  borderSide: BorderSide(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .outline,
                                                  ),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            20,
                                                          ),
                                                      borderSide: BorderSide(
                                                        color: Theme.of(context)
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
                                                    .labelMedium,
                                              ),
                                              onPressed: () async {
                                                var navigator = Navigator.of(
                                                  context,
                                                );
                                                final user =
                                                    supabase.auth.currentUser;
                                                final eventDate =
                                                    _selectedEventDate;
                                                final startTime =
                                                    _selectedStartTime;
                                                final endTime =
                                                    _selectedEndTime;
                                                final missingFields = <String>[
                                                  if (nameFieldController.text
                                                      .trim()
                                                      .isEmpty)
                                                    'Name',
                                                  if (eventDate == null ||
                                                      dateFieldController.text
                                                          .trim()
                                                          .isEmpty)
                                                    'Date',
                                                  if (startTime == null ||
                                                      startTimeController.text
                                                          .trim()
                                                          .isEmpty)
                                                    'Start Time',
                                                  if (endTime == null ||
                                                      endTimeController.text
                                                          .trim()
                                                          .isEmpty)
                                                    'End Time',
                                                ];

                                                // Create event and store in database
                                                if (missingFields.isNotEmpty) {
                                                  await showDialog<void>(
                                                    context: context,
                                                    builder: (dialogContext) =>
                                                        AlertDialog(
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
                                                              child: const Text(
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
                                                      nameFieldController.text,
                                                  description:
                                                      notesTextController.text
                                                          .trim()
                                                          .isEmpty
                                                      ? null
                                                      : notesTextController.text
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
                                                  startTime: _dateTimeFor(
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
                                                  playlistId: widget.playlistId,
                                                );

                                                if (!mounted) return;
                                                _selectedStartTime = null;
                                                _selectedEndTime = null;
                                                selectedEventIcon = Icons.build;
                                                locationFieldController.clear();
                                                _refreshEvents();
                                                navigator.pop();

                                                nameFieldController.text = "";
                                                endTimeController.text = "";
                                                startTimeController.text = "";
                                                notesTextController.text = "";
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
                          eventName: nowPlayingEvent?['event_name'] as String?,
                          eventIcon: nowPlayingEvent == null
                              ? null
                              : eventIconForCodepoint(
                                  nowPlayingEvent['icon_codePoint'] as int?,
                                ),
                          startTime: nowPlayingEvent == null
                              ? null
                              : DateTime.parse(
                                  nowPlayingEvent['start_time'] as String,
                                ).toLocal(),
                          endTime: nowPlayingEvent == null
                              ? null
                              : DateTime.parse(
                                  nowPlayingEvent['end_time'] as String,
                                ).toLocal(),
                          onPrevious: _loadedEvents.length > 1
                              ? () => _stepNowPlaying(-1)
                              : null,
                          onNext: _loadedEvents.length > 1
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
                                  navigator.push(
                                    slideUpRoute(
                                      NowPlayingView(
                                        eventTitle:
                                            nowPlayingEvent['event_name']
                                                as String,
                                        eventIcon: Icon(
                                          eventIconForCodepoint(
                                            nowPlayingEvent["icon_codePoint"]
                                                as int?,
                                          ),
                                          size: 80,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                        eventLocation:
                                            nowPlayingEvent["location"],
                                        notesText:
                                            nowPlayingEvent["description"],
                                      ),
                                    ),
                                  );
                                },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
