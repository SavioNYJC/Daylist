import 'package:daylist/components/app_button.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/screens/settings_page.dart';
import 'package:daylist/services/archive_service.dart';
import 'package:daylist/components/swipe_action_tile.dart';
import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:daylist/transitions/hero_shuttles.dart';
import 'package:daylist/components/glass.dart';

import 'dart:async';

import 'package:daylist/components/accepted_blend_card.dart';
import 'package:daylist/components/app_tutorial.dart';
import 'package:daylist/components/centered_refresh_indicator.dart';
import 'package:daylist/components/home_tab_bar.dart';
import 'package:daylist/utils/add_content.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/screens/blend_page.dart';
import 'package:daylist/screens/create_blend_dialog.dart';
import 'package:daylist/screens/now_playing_view.dart';
import 'package:daylist/screens/pending_blends_page.dart';
import 'package:daylist/screens/playlist.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/services/playlist_event_service.dart';
import 'package:daylist/utils/calendar_date.dart';
import 'package:daylist/utils/themes.dart';
import 'package:daylist/utils/appearance_preferences.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:daylist/transitions/slide_up.dart';

import 'package:daylist/utils/user_facing_error.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showcaseview/showcaseview.dart';

typedef BlendHomeLoader = Future<BlendHomeData> Function();
typedef BlendInvitationCreator = Future<void> Function(
  String username,
  List<DateTime> dates,
  String? description,
);
typedef HomePlaylistLoader = Future<List<dynamic>> Function();
typedef HomeActiveEventLoader = Future<HomeActiveEvent?> Function();

class HomeActiveEvent {
  const HomeActiveEvent({
    required this.name,
    required this.playlistId,
    this.eventId,
    this.iconCodepoint,
    this.isCompleted = false,
    this.startTime,
    this.endTime,
  });

  final String name;
  final String playlistId;
  final String? eventId;
  final int? iconCodepoint;
  final bool isCompleted;
  final DateTime? startTime;
  final DateTime? endTime;
}

HomeActiveEvent? homeActiveEventFromRow(Map<String, dynamic> row) {
  final startValue = row['start_time'];
  final playlistItems = row['playlist_items'];
  if (startValue is! String || playlistItems is! List) return null;

  final startTime = DateTime.parse(startValue).toLocal();
  for (final item in playlistItems) {
    if (item is! Map || item['playlists'] is! Map) continue;
    final playlist = item['playlists'] as Map;
    final date = playlist['date'];
    final playlistId = playlist['id'];
    if (date is! String ||
        playlistId is! String ||
        !isSameCalendarDay(DateTime.parse(date).toLocal(), startTime)) {
      continue;
    }

    return HomeActiveEvent(
      name: row['event_name'] as String,
      playlistId: playlistId,
      eventId: row['id'] as String?,
      iconCodepoint: row['icon_codepoint'] as int?,
      isCompleted: row['completed_at'] != null,
      startTime: DateTime.parse(startValue).toLocal(),
      endTime: row['end_time'] is String
          ? DateTime.parse(row['end_time'] as String).toLocal()
          : null,
    );
  }
  return null;
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.blendLoader,
    this.blendCreator,
    this.playlistLoader,
    this.activeEventLoader,
    this.supabaseClient,
    this.userId,
  });

  final BlendHomeLoader? blendLoader;
  final BlendInvitationCreator? blendCreator;
  final HomePlaylistLoader? playlistLoader;
  final HomeActiveEventLoader? activeEventLoader;
  final SupabaseClient? supabaseClient;
  final String? userId;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _tutorialScope = appTutorialShowcaseScope;
  static const _tutorialStepCount = appTutorialStepCount;
  static const _tutorialSteps = appTutorialStepTitles;

  final GlobalKey _playlistCreateTutorialKey = GlobalKey();
  final GlobalKey _blendsTabTutorialKey = GlobalKey();
  final GlobalKey _blendCreateTutorialKey = GlobalKey();
  late final ShowcaseView _showcaseView;

  late Future<BlendHomeData> _blendFuture = _loadBlends();
  late Future<List<dynamic>> _playlistsFuture = _loadPlaylists();
  Timer? _activeEventRefreshTimer;
  Timer? _nowPlayingTimer;
  // Reload when the app comes back to the foreground, e.g. after a friend
  // accepted a blend while it was in the background.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: () => _refreshAll(),
  );
  HomeActiveEvent? _activeEvent;
  String? _activePlaylistId;
  List<EventRow> _activePlaylistEvents = [];
  final Set<String> _completedEventIds = {};
  final Set<String> _pendingCompletionEventIds = {};
  String? _nowPlayingEventId;
  bool _isInviting = false;
  String? _surfaceHeroPlaylistId;

  BlendService get _blendService => BlendService(Supabase.instance.client);

  SupabaseClient get supabase =>
      widget.supabaseClient ?? Supabase.instance.client;
  final Set<String> _removedPlaylistIds = {};
  // Brought back by Undo; these grow back in instead of popping in.
  final Set<String> _restoredPlaylistIds = {};

  ArchiveService get _archiveService => ArchiveService(supabase);

  Future<BlendHomeData> _loadBlends() =>
      widget.blendLoader?.call() ?? _blendService.loadHomeData();

  Future<List<dynamic>> _loadPlaylists() async {
    if (widget.playlistLoader case final loader?) return loader();

    final user = supabase.auth.currentUser;
    if (user == null) {
      throw StateError('You must be signed in to load playlists');
    }

    final rows = await supabase
        .from('playlists')
        .select()
        .eq('user_id', user.id)
        // Past days live in the archive; a day's margin covers time zones.
        .gte(
          'date',
          DateFormat('yyyy-MM-dd')
              .format(DateTime.now().subtract(const Duration(days: 1))),
        )
        .order('date', ascending: true);
    // Time ranges load with the list, so the section has a single spinner
    // instead of one per row.
    final timeRanges = await Future.wait(
      rows.map((row) => _timeRangeOrEmpty(row['id'] as String)),
    );
    return [
      for (var i = 0; i < rows.length; i++)
        {...rows[i], 'time_range': timeRanges[i]},
    ];
  }

  Future<Map<String, DateTime?>> _timeRangeOrEmpty(String playlistId) async {
    try {
      return await getPlaylistTimeRange(playlistId);
    } catch (error) {
      debugPrint('Loading playlist time range failed: $error');
      return const {};
    }
  }

  /// The id of the playlist already on [day], if any.
  Future<String?> _playlistIdForDay(DateTime day) async {
    final playlists = await _playlistsFuture.catchError((Object _) => []);
    for (final playlist in playlists) {
      final date = DateTime.parse(playlist['date'] as String).toLocal();
      if (isSameCalendarDay(date, day)) return playlist['id'] as String;
    }
    return null;
  }

  Future<HomeActiveEvent?> _loadActiveEvent() async {
    if (widget.activeEventLoader case final loader?) return loader();

    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final now = DateTime.now();
    final nowUtc = now.toUtc().toIso8601String();
    final rows = await supabase
        .from('events')
        .select(
          'id, event_name, icon_codepoint, completed_at, start_time, end_time, '
          'playlist_items!inner(playlist_id, '
          'playlists!inner(id, user_id, date))',
        )
        .eq('user_id', userId)
        .eq('playlist_items.playlists.user_id', userId)
        .lte('start_time', nowUtc)
        .gt('end_time', nowUtc)
        .order('start_time', ascending: false);

    for (final row in rows) {
      final activeEvent = homeActiveEventFromRow(
        Map<String, dynamic>.from(row),
      );
      if (activeEvent != null) return activeEvent;
    }

    return null;
  }

  String? _eventIdForNow([Iterable<EventRow>? source]) {
    final now = DateTime.now();
    for (final event in source ?? _activePlaylistEvents) {
      if (!now.isBefore(eventStart(event)) && now.isBefore(eventEnd(event))) {
        return event['id'] as String;
      }
    }
    return null;
  }

  void _scheduleNowPlayingUpdate() {
    _nowPlayingTimer?.cancel();
    final now = DateTime.now();
    DateTime? nextBoundary;
    for (final event in _activePlaylistEvents) {
      for (final boundary in [eventStart(event), eventEnd(event)]) {
        if (boundary.isAfter(now) &&
            (nextBoundary == null || boundary.isBefore(nextBoundary))) {
          nextBoundary = boundary;
        }
      }
    }
    if (nextBoundary == null) return;

    _nowPlayingTimer = Timer(nextBoundary.difference(now), () {
      if (!mounted) return;
      setState(() => _nowPlayingEventId = _eventIdForNow());
      _scheduleNowPlayingUpdate();
    });
  }

  void _stepNowPlaying(int step) {
    if (_activePlaylistEvents.isEmpty) return;
    final currentIndex = _activePlaylistEvents.indexWhere(
      (event) => event['id'] == _nowPlayingEventId,
    );
    final nextIndex = (currentIndex + step).clamp(
      0,
      _activePlaylistEvents.length - 1,
    );
    setState(
      () =>
          _nowPlayingEventId = _activePlaylistEvents[nextIndex]['id'] as String,
    );
  }

  void _selectNowPlayingEvent(String eventId) {
    if (_nowPlayingEventId != eventId) {
      setState(() => _nowPlayingEventId = eventId);
    }
  }

  PlaylistEventService _playlistServiceForActive() {
    final playlistId = _activePlaylistId;
    if (playlistId == null) {
      throw StateError('There is no active playlist to update.');
    }
    return PlaylistEventService(playlistId, client: supabase);
  }

  Future<bool> _toggleEventCompletion(String eventId) async {
    if (!_pendingCompletionEventIds.add(eventId)) {
      return _completedEventIds.contains(eventId);
    }
    final completed = !_completedEventIds.contains(eventId);
    void apply(bool value) {
      setState(() {
        if (value) {
          _completedEventIds.add(eventId);
        } else {
          _completedEventIds.remove(eventId);
        }
        for (final event in _activePlaylistEvents) {
          if (event['id'] == eventId) {
            event['completed_at'] = value
                ? DateTime.now().toUtc().toIso8601String()
                : null;
          }
        }
      });
    }

    apply(completed);
    try {
      await _playlistServiceForActive().setEventCompleted(eventId, completed);
      return completed;
    } catch (error) {
      debugPrint('Updating event completion failed: $error');
      if (mounted) apply(!completed);
      _showMessage(userFacingError(error));
      return !completed;
    } finally {
      _pendingCompletionEventIds.remove(eventId);
    }
  }

  Future<void> _saveEventDetails(
    String eventId,
    String eventName, {
    required String? description,
    required String? location,
    required int iconCodepoint,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    await _playlistServiceForActive().saveEventDetails(
      eventId,
      eventName,
      description,
      location: location,
      iconCodepoint: iconCodepoint,
      startTime: startTime,
      endTime: endTime,
    );
    if (!mounted) return;
    setState(() {
      final event = _activePlaylistEvents.firstWhere(
        (event) => event['id'] == eventId,
      );
      event['event_name'] = eventName;
      event['description'] = description;
      event['location'] = location;
      event['icon_codepoint'] = iconCodepoint;
      event['start_time'] = startTime.toUtc().toIso8601String();
      event['end_time'] = endTime.toUtc().toIso8601String();
      _activePlaylistEvents = eventsInChronologicalOrder(_activePlaylistEvents);
      _nowPlayingEventId = _eventIdForNow();
    });
    _scheduleNowPlayingUpdate();
  }

  Future<void> _openNowPlaying(
    String eventId, {
    required String playlistId,
    required String nameHeroTag,
  }) async {
    if (_activePlaylistId != playlistId ||
        !_activePlaylistEvents.any((event) => event['id'] == eventId)) {
      try {
        final loaded = await PlaylistEventService(
          playlistId,
          client: supabase,
        ).loadEvents();
        if (!mounted) return;
        setState(() {
          _activePlaylistId = playlistId;
          _activePlaylistEvents = loaded.events;
          _completedEventIds
            ..clear()
            ..addAll(loaded.completedIds);
          _nowPlayingEventId = eventId;
        });
        _scheduleNowPlayingUpdate();
      } catch (error) {
        debugPrint('Loading playlist events for Now Playing failed: $error');
        if (mounted) _showMessage(userFacingError(error));
        return;
      }
    }

    final eventIndex = _activePlaylistEvents.indexWhere(
      (event) => event['id'] == eventId,
    );
    if (eventIndex < 0) {
      _showMessage('This event is no longer available. Refresh and try again.');
      return;
    }
    final event = _activePlaylistEvents[eventIndex];
    Navigator.of(context).push(
      slideUpRoute(
        NowPlayingView(
          events: _activePlaylistEvents,
          initialEventId: event['id'] as String,
          completedEventIds: _completedEventIds,
          onToggleCompletion: _toggleEventCompletion,
          onSaveEventDetails: _saveEventDetails,
          onEventSelected: _selectNowPlayingEvent,
          startTime: eventStart(event),
          endTime: eventEnd(event),
          isEditing: false,
          eventNameHeroTag: nameHeroTag,
        ),
      ),
    );
  }

  Future<void> _openPlaylist(
    String playlistId, {
    bool tutorialFlow = false,
  }) async {
    final initialNowPlayingEvent = _initialNowPlayingEventForPlaylist(
      playlistId,
    );
    final surfaceHeroPlaylistId = _nowPlayingCardPlaylistId();
    final surfaceHeroActive =
        surfaceHeroPlaylistId != null &&
        (surfaceHeroPlaylistId == playlistId || initialNowPlayingEvent != null);
    if (surfaceHeroActive) {
      setState(() => _surfaceHeroPlaylistId = surfaceHeroPlaylistId);
    }
    final route = CupertinoPageRoute<void>(
      builder: (_) => Playlist(
        playlistId: playlistId,
        initialNowPlayingEvent: initialNowPlayingEvent,
        enableInitialSurfaceHero: surfaceHeroActive,
        surfaceHeroPlaylistId: surfaceHeroPlaylistId,
        tutorialFlow: tutorialFlow,
        tutorialShowcase: tutorialFlow ? _showcaseView : null,
        onTutorialComplete: tutorialFlow ? _markTutorialComplete : null,
      ),
    );
    try {
      await Navigator.of(context).push(route);
      // Wait for the back-swipe/slide to finish before rebuilding Home.
      await route.completed;
    } finally {
      if (mounted &&
          surfaceHeroActive &&
          _surfaceHeroPlaylistId == surfaceHeroPlaylistId) {
        setState(() => _surfaceHeroPlaylistId = null);
      }
    }
    // Completion may have changed inside the playlist.
    if (mounted) await _refreshActiveEvent(forcePlaylistReload: true);
  }

  String? _nowPlayingCardPlaylistId() {
    final hasCurrentEvent = _activePlaylistEvents.any(
      (event) => event['id'] == _nowPlayingEventId,
    );
    return hasCurrentEvent
        ? _activePlaylistId
        : _activeEvent?.playlistId ?? _activePlaylistId;
  }

  EventRow? _initialNowPlayingEventForPlaylist(String playlistId) {
    if (_activePlaylistId == playlistId) {
      for (final event in _activePlaylistEvents) {
        if (event['id'] == _nowPlayingEventId) return event;
      }
    }

    final fallbackEvent = _activeEvent;
    if (fallbackEvent == null) return null;

    return {
      'id': fallbackEvent.eventId,
      'event_name': fallbackEvent.name,
      'icon_codepoint': fallbackEvent.isCompleted
          ? Icons.check.codePoint
          : fallbackEvent.iconCodepoint,
      'start_time': fallbackEvent.startTime?.toUtc().toIso8601String(),
      'end_time': fallbackEvent.endTime?.toUtc().toIso8601String(),
    };
  }

  Future<Map<String, DateTime?>> getPlaylistTimeRange(String playlistId) async {
    final response = await supabase.rpc(
      "get_playlist_time_range",
      params: {"p_playlist_id": playlistId},
    );

    final result = response[0];

    return {
      "earliest_start_time": result["earliest_start_time"] != null
          ? DateTime.parse(result["earliest_start_time"]).toLocal()
          : null,
      "latest_end_time": result["latest_end_time"] != null
          ? DateTime.parse(result["latest_end_time"]).toLocal()
          : null,
    };
  }

  void _refreshPlaylists() {
    setState(() {
      _removedPlaylistIds.clear();
      _restoredPlaylistIds.clear();
      _playlistsFuture = _loadPlaylists();
    });
  }

  void _refreshBlends() {
    setState(() {
      _blendFuture = _loadBlends();
    });
  }

  Future<void> _refreshAll() async {
    _refreshBlends();
    _refreshPlaylists();
    await Future.wait<Object?>([
      _blendFuture.then<Object?>((value) => value, onError: (_) => null),
      _playlistsFuture.then<Object?>((value) => value, onError: (_) => null),
      _refreshActiveEvent(forcePlaylistReload: true),
    ]);
  }

  Future<void> _refreshActiveEvent({bool forcePlaylistReload = false}) async {
    try {
      final activeEvent = await _loadActiveEvent();
      var playlistId = _activePlaylistId;
      var events = _activePlaylistEvents;
      var completedIds = Set<String>.of(_completedEventIds);
      // With nothing on right now, still reload the last playlist: its events
      // may have been deleted.
      final targetId = activeEvent?.playlistId ?? playlistId;
      if (targetId != null &&
          widget.activeEventLoader == null &&
          (forcePlaylistReload || targetId != playlistId)) {
        final loaded = await PlaylistEventService(
          targetId,
          client: supabase,
        ).loadEvents();
        playlistId = targetId;
        events = loaded.events;
        completedIds = loaded.completedIds;
      }

      if (!mounted) return;
      setState(() {
        _activeEvent = activeEvent;
        _activePlaylistId = playlistId;
        _activePlaylistEvents = events;
        _completedEventIds
          ..clear()
          ..addAll(completedIds);
        _nowPlayingEventId = _eventIdForNow(events);
      });
      _scheduleNowPlayingUpdate();
    } catch (error) {
      debugPrint('Loading the active event failed: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    _showcaseView = ShowcaseView.register(
      scope: _tutorialScope,
      overlayColor: Colors.black,
      overlayOpacity: 0.82,
      disableBarrierInteraction: true,
    );
    _lifecycleListener;
    // Start loading blends now so the Blends tab is ready when opened.
    _blendFuture;
    _refreshActiveEvent();
    _activeEventRefreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshActiveEvent(),
    );
    unawaited(_maybeStartTutorial());
  }

  @override
  void dispose() {
    _activeEventRefreshTimer?.cancel();
    _nowPlayingTimer?.cancel();
    _lifecycleListener.dispose();
    _showcaseView.unregister();
    super.dispose();
  }

  String _tutorialPreferenceKey(String userId) =>
      'daylist_tutorial_v2_completed_$userId';

  String _tutorialPlaylistPreferenceKey(String userId) =>
      'daylist_tutorial_v2_playlist_$userId';

  Future<void> _maybeStartTutorial() async {
    final userId = widget.userId;
    if (userId == null) return;

    final preferences = await SharedPreferences.getInstance();
    if (!mounted ||
        preferences.getBool(_tutorialPreferenceKey(userId)) == true) {
      return;
    }

    final tutorialPlaylistId = preferences.getString(
      _tutorialPlaylistPreferenceKey(userId),
    );
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted || widget.userId != userId) return;
    if (tutorialPlaylistId != null) {
      await _openPlaylist(tutorialPlaylistId, tutorialFlow: true);
      return;
    }
    await _startTutorial();
  }

  Future<void> _startTutorial() async {
    if (!mounted) return;
    setState(() {
      _tabIndex = 0;
      _openedTabs.add(1);
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _showcaseView.startShowCase([
      _playlistCreateTutorialKey,
      _blendsTabTutorialKey,
      _blendCreateTutorialKey,
    ]);
  }

  void _markTutorialComplete() {
    final userId = widget.userId;
    if (userId != null) unawaited(_saveTutorialCompletion(userId));
  }

  Future<void> _saveTutorialCompletion(String userId) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(
      _tutorialPreferenceKey(userId),
      true,
    );
    await preferences.remove(_tutorialPlaylistPreferenceKey(userId));
    if (!saved) debugPrint('Saving the app tutorial completion failed.');
  }

  Future<void> _saveTutorialPlaylistId(String playlistId) async {
    final userId = widget.userId;
    if (userId == null) {
      throw StateError('A signed-in user is required for tutorial progress.');
    }
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _tutorialPlaylistPreferenceKey(userId),
      playlistId,
    );
    if (!saved) debugPrint('Saving the tutorial playlist ID failed.');
  }

  Future<void> _advanceTutorial(GlobalKey currentKey, {int? selectTab}) async {
    if (selectTab != null) _selectTab(selectTab);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) _showcaseView.completed(currentKey);
  }

  void _beginRequiredPlaylistCreation() {
    _showcaseView.dismiss();
    unawaited(_openNewPlaylist(requiredForTutorial: true));
  }

  Widget _tutorialSpotlight({
    required GlobalKey key,
    required int step,
    required String description,
    required VoidCallback onNext,
    required Widget child,
    String nextLabel = 'Next',
  }) {
    return AppTutorialSpotlight(
      showcaseKey: key,
      scope: _tutorialScope,
      step: step,
      stepCount: _tutorialStepCount,
      title: _tutorialSteps[step - 1],
      description: description,
      onNext: onNext,
      nextLabel: nextLabel,
      child: child,
    );
  }

  String _errorMessage(Object? error) {
    if (error is BlendServiceException) return error.message;
    return userFacingError(error);
  }

  void _showMessage(String message) => showAppSnackBar(context, message);

  Future<void> _inviteBlend() async {
    final draft = await showModalBottomSheet<BlendInvitationDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => CreateBlendDialog(
        usernameSearch: widget.blendCreator == null
            ? _blendService.searchUsernames
            : null,
      ),
    );
    if (draft == null || !mounted) return;

    setState(() => _isInviting = true);
    try {
      if (widget.blendCreator case final creator?) {
        await creator(draft.username, draft.selectedDates, draft.description);
      } else {
        await _blendService.inviteByUsername(
          draft.username,
          selectedDates: draft.selectedDates,
          description: draft.description,
        );
      }
      if (!mounted) return;
      _showMessage('Invitation sent to ${draft.username}.');
      _refreshBlends();
    } on BlendServiceException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (error) {
      debugPrint('Sending blend invitation failed: $error');
      if (mounted) _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _isInviting = false);
    }
  }

  Future<PlaylistData?> _openNewPlaylist({
    bool requiredForTutorial = false,
  }) async {
    final TextEditingController nameFieldController = TextEditingController();
    final TextEditingController dateFieldController = TextEditingController();
    DateTime? selectedEventDate;

    final createdPlaylist = await showModalBottomSheet<PlaylistData>(
      backgroundColor: Theme.of(context).colorScheme.surface,
      context: context,
      isScrollControlled: true,
      isDismissible: !requiredForTutorial,
      enableDrag: !requiredForTutorial,
      builder: (context) => PopScope<PlaylistData?>(
        canPop: !requiredForTutorial,
        child: Padding(
          // Follows the keyboard frame by frame; an animated padding would
          // restart its tween every frame and lag behind it.
          padding: EdgeInsets.fromLTRB(
            12,
            12,
            12,
            MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'Create new playlist',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      if (requiredForTutorial) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Create a playlist to continue your guided tour.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameFieldController,
                  decoration: InputDecoration(
                    hintText: 'Name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: dateFieldController,
                  readOnly: true,
                  onTap: () async {
                    final localizations = MaterialLocalizations.of(context);
                    final pickedDate = await showDatePicker(
                      context: context,
                      initialDate: selectedEventDate ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );

                    if (pickedDate != null) {
                      selectedEventDate = DateTime(
                        pickedDate.year,
                        pickedDate.month,
                        pickedDate.day,
                      );
                      dateFieldController.text = localizations.formatMediumDate(
                        pickedDate,
                      );
                    }
                  },
                  decoration: InputDecoration(
                    hintText: "Date",
                    suffixIcon: AppIcon(Icons.calendar_today),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                AppButton(
                  label: 'Create',
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    final user = supabase.auth.currentUser;
                    final eventDate = selectedEventDate;

                    if (user == null) {
                      showAppSnackBar(
                        context,
                        'You must be signed in to create a playlist.',
                      );
                      return;
                    }

                    final playlistName = nameFieldController.text.trim();
                    if (requiredForTutorial && playlistName.isEmpty) {
                      showAppSnackBar(context, 'Enter a playlist name.');
                      return;
                    }
                    if (eventDate == null) {
                      showAppSnackBar(context, 'Select a valid date.');
                      return;
                    }

                    final existingId = await _playlistIdForDay(eventDate);
                    if (!context.mounted) return;
                    if (existingId != null) {
                      if (requiredForTutorial) {
                        showAppSnackBar(
                          context,
                          'Choose a day without a playlist to create a new one.',
                        );
                        return;
                      }
                      navigator.pop();
                      if (!mounted) return;
                      _showMessage('Opened your playlist for that day');
                      unawaited(_openPlaylist(existingId));
                      return;
                    }

                    try {
                      final playlist = await addPlaylistData(
                        playlistName: playlistName,
                        date: eventDate,
                        client: supabase,
                      );
                      if (requiredForTutorial) {
                        await _saveTutorialPlaylistId(playlist.id);
                      }
                      if (!context.mounted) return;
                      _refreshPlaylists();
                      navigator.pop(playlist);
                    } catch (error) {
                      debugPrint('Creating playlist failed: $error');
                      if (!context.mounted) return;
                      showAppSnackBar(
                        context,
                        error is PostgrestException && error.code == '23505'
                            ? 'You already have a playlist for that day.'
                            : userFacingError(error),
                      );
                    }
                  },
                ),
                const SizedBox(height: 60),
              ],
            ),
          ),
        ),
      ),
    );
    await routeTransitionsSettled();
    nameFieldController.dispose();
    dateFieldController.dispose();

    if (createdPlaylist == null || !mounted) return createdPlaylist;
    if (requiredForTutorial) {
      await _openPlaylist(createdPlaylist.id, tutorialFlow: true);
    }
    return createdPlaylist;
  }

  Future<void> _openPendingBlends() async {
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => PendingBlendsPage(blendLoader: widget.blendLoader),
      ),
    );
    // Invitations may have been accepted or declined there. Refresh once
    // the slide back has finished so the rebuild doesn't land mid-slide.
    await routeTransitionsSettled();
    if (mounted) _refreshBlends();
  }

  void _hidePlaylist(String playlistId) {
    setState(() => _removedPlaylistIds.add(playlistId));
  }

  void _restorePlaylist(String playlistId) {
    if (!mounted) return;
    setState(() {
      _removedPlaylistIds.remove(playlistId);
      _restoredPlaylistIds.add(playlistId);
    });
  }

  /// Swiped left and confirmed: hidden now, deleted for real only once the
  /// Undo window closes.
  void _deletePlaylist(String playlistId) {
    _hidePlaylist(playlistId);
    var undone = false;
    // shortcut: if the app is closed during the Undo window the playlist
    // isn't deleted; move deletion server-side if that matters.
    showAppSnackBar(
      context,
      'Playlist deleted',
      icon: Icons.delete_outline,
      onUndo: () {
        undone = true;
        _restorePlaylist(playlistId);
      },
    ).closed.then((_) async {
      if (undone) return;
      try {
        await _archiveService.deletePlaylist(playlistId);
        if (mounted) {
          unawaited(_refreshActiveEvent(forcePlaylistReload: true));
        }
      } catch (error) {
        debugPrint('Deleting playlist failed: $error');
        _restorePlaylist(playlistId);
        if (mounted) _showMessage(_archiveError(error));
      }
    });
  }

  String _archiveError(Object error) =>
      error is ArchiveServiceException ? error.message : userFacingError(error);

  Widget _buildNowPlayingCard() {
    EventRow? nowPlaying;
    for (final event in _activePlaylistEvents) {
      if (event['id'] == _nowPlayingEventId) nowPlaying = event;
    }
    final fallbackEvent = nowPlaying == null ? _activeEvent : null;
    final nowPlayingId = nowPlaying?['id'] as String? ?? fallbackEvent?.eventId;
    final visibleEvents = _activePlaylistEvents;
    final eventPlaylistId = _nowPlayingCardPlaylistId();

    final surfaceHeroActive =
        eventPlaylistId != null && _surfaceHeroPlaylistId == eventPlaylistId;
    final card = NowPlayingCard(
      eventKey: nowPlayingId ?? fallbackEvent?.playlistId ?? eventPlaylistId,
      eventNameHeroTag: nowPlayingId == null || surfaceHeroActive
          ? null
          : 'now-playing-card-event-name-$nowPlayingId',
      eventName: nowPlaying?['event_name'] as String? ?? fallbackEvent?.name,
      startTime: nowPlaying == null
          ? fallbackEvent?.startTime
          : eventStart(nowPlaying),
      endTime: nowPlaying == null
          ? fallbackEvent?.endTime
          : eventEnd(nowPlaying),
      onPrevious: visibleEvents.length > 1 ? () => _stepNowPlaying(-1) : null,
      onNext: visibleEvents.length > 1 ? () => _stepNowPlaying(1) : null,
      onTap: nowPlaying != null
          ? eventPlaylistId == null
                ? null
                : () => _openNowPlaying(
                    nowPlayingId!,
                    playlistId: eventPlaylistId,
                    nameHeroTag: 'now-playing-card-event-name-$nowPlayingId',
                  )
          : fallbackEvent != null && fallbackEvent.eventId != null
          ? () => _openNowPlaying(
              fallbackEvent.eventId!,
              playlistId: fallbackEvent.playlistId,
              nameHeroTag: 'now-playing-card-event-name-$nowPlayingId',
            )
          : fallbackEvent != null
          ? () => _openPlaylist(fallbackEvent.playlistId)
          : null,
    );
    if (!surfaceHeroActive) return card;
    return Hero(
      createRectTween: linearRectTween,
      tag: 'now-playing-card-surface-$eventPlaylistId',
      child: Material(type: MaterialType.transparency, child: card),
    );
  }

  List<HomeTab> get _tabs => [
    HomeTab(
      key: ValueKey('home-tab-playlists'),
      label: 'Playlists',
      icon: Icons.queue_music_outlined,
      selectedIcon: Icons.queue_music,
    ),
    HomeTab(
      key: ValueKey('home-tab-blends'),
      label: 'Blends',
      icon: Icons.join_inner,
      selectedIcon: Icons.join_full,
      wrapButton: (child) => _tutorialSpotlight(
        key: _blendsTabTutorialKey,
        step: 2,
        description:
            'A Blend compares chosen days with a friend who uses Daylist. '
            'They see your event names and times for those days, not your '
            'locations or notes. Next, we’ll show where to start one.',
        onNext: () =>
            unawaited(_advanceTutorial(_blendsTabTutorialKey, selectTab: 1)),
        child: child,
      ),
    ),
    HomeTab(
      key: ValueKey('home-tab-settings'),
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
    ),
  ];

  int _tabIndex = 0;
  // Tabs are built the first time they're opened, then kept so their
  // scroll position and loaded data survive switching away.
  final Set<int> _openedTabs = {0};

  void _selectTab(int index) {
    if (index == _tabIndex) return;
    setState(() {
      _tabIndex = index;
      _openedTabs.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [_buildPlaylistsTab, _buildBlendsTab, _buildSettingsTab];
    return PopScope(
      // Back on another tab returns to Playlists before leaving the app.
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _selectTab(0);
      },
      child: Scaffold(
        // No text fields here: don't re-lay out the page while a sheet's
        // keyboard slides in over it.
        resizeToAvoidBottomInset: false,
        // Tabs scroll under the floating bar; its height reaches them as
        // bottom padding.
        extendBody: true,
        body: IndexedStack(
          index: _tabIndex,
          children: [
            for (var i = 0; i < tabs.length; i++)
              // Hidden tabs stay out of page transitions: their heroes
              // would otherwise fly too.
              HeroMode(
                enabled: i == _tabIndex,
                child: _openedTabs.contains(i)
                    ? tabs[i]()
                    : const SizedBox.shrink(),
              ),
          ],
        ),
        bottomNavigationBar: HomeTabBar(
          tabs: _tabs,
          selectedIndex: _tabIndex,
          onSelected: _selectTab,
        ),
      ),
    );
  }

  Widget _buildSettingsTab() => const SettingsPage(showBackButton: false);

  Widget _buildPlaylistsTab() {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      extendBodyBehindAppBar: true,
      appBar: CustomAppbar(
        title: 'My playlists',
        caption: 'Your days, at a glance',
        noBackButton: true,
        bigTitle: true,
        translucent: true,
        section: AppearanceSections.myPlaylists,
      ),
      body: SectionAppearance(
        section: AppearanceSections.myPlaylists,
        child: Builder(
          builder: (context) {
            final tabBarInset = MediaQuery.paddingOf(context).bottom;
            return Stack(
              children: [
                ScrollConfiguration(
                  behavior: const MaterialScrollBehavior().copyWith(
                    overscroll: false,
                  ),
                  child: CenteredRefreshIndicator(
                    onRefresh: _refreshAll,
                    child: ListView(
                      // Always scrollable so pull-to-refresh works on short
                      // content.
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        20,
                        217,
                        20,
                        200 + tabBarInset,
                      ),
                      children: [_buildPlaylistList()],
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: tabBarInset,
                  child: GlassGroup(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              right: 10,
                              bottom: 10,
                            ),
                            child: _buildAddButton(
                              key: const ValueKey('new-playlist-action'),
                              tooltip: 'New playlist',
                              onPressed: () => unawaited(_openNewPlaylist()),
                              showcaseKey: _playlistCreateTutorialKey,
                              tutorialStep: 1,
                              tutorialDescription:
                                  'A playlist is a plan for one day. Tap +, '
                                  'name it and choose a date, then add timed '
                                  'events. Each day can have one playlist.',
                              tutorialNext: () => unawaited(
                                _advanceTutorial(_playlistCreateTutorialKey),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: _buildNowPlayingCard(),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBlendsTab() {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      extendBodyBehindAppBar: true,
      appBar: CustomAppbar(
        title: 'Blends',
        caption: 'Days you plan with friends',
        noBackButton: true,
        bigTitle: true,
        translucent: true,
        action: _buildPendingBlendsButton(),
        section: AppearanceSections.blends,
      ),
      body: SectionAppearance(
        section: AppearanceSections.blends,
        child: Builder(
          builder: (context) {
            final tabBarInset = MediaQuery.paddingOf(context).bottom;
            return Stack(
              children: [
                ScrollConfiguration(
                  behavior: const MaterialScrollBehavior().copyWith(
                    overscroll: false,
                  ),
                  child: CenteredRefreshIndicator(
                    onRefresh: () async {
                      _refreshBlends();
                      await _blendFuture.then<Object?>(
                        (value) => value,
                        onError: (_) => null,
                      );
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        20,
                        217,
                        20,
                        100 + tabBarInset,
                      ),
                      children: [_buildBlendContent()],
                    ),
                  ),
                ),
                Positioned(
                  right: 10,
                  bottom: tabBarInset + 10,
                  child: _buildAddButton(
                    key: const ValueKey('new-blend-action'),
                    tooltip: 'New blend',
                    onPressed: _isInviting ? null : _inviteBlend,
                    busy: _isInviting,
                    showcaseKey: _blendCreateTutorialKey,
                    tutorialStep: 3,
                    tutorialDescription:
                        'Tap +, enter your friend’s username, choose up to 7 '
                        'dates and add an optional description. Create sends a '
                        'real invitation they must accept. Next, you’ll make a '
                        'new playlist and practice with it.',
                    tutorialNext: _beginRequiredPlaylistCreation,
                    tutorialNextLabel: 'Create my playlist',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildAddButton({
    required Key key,
    required String tooltip,
    required VoidCallback? onPressed,
    GlobalKey? showcaseKey,
    int? tutorialStep,
    String? tutorialDescription,
    VoidCallback? tutorialNext,
    String tutorialNextLabel = 'Next',
    bool busy = false,
  }) {
    final button = Tooltip(
      message: tooltip,
      child: GlassButton(
        key: key,
        height: 64,
        width: 64,
        style: glassCardStyleFor(context),
        onPressed: onPressed,
        child: busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const AppIcon(Icons.add, size: 24),
      ),
    );
    if (showcaseKey == null ||
        tutorialStep == null ||
        tutorialDescription == null ||
        tutorialNext == null) {
      return button;
    }
    return _tutorialSpotlight(
      key: showcaseKey,
      step: tutorialStep,
      description: tutorialDescription,
      onNext: tutorialNext,
      nextLabel: tutorialNextLabel,
      child: button,
    );
  }

  Widget _buildPendingBlendsButton() {
    return FutureBuilder<BlendHomeData>(
      future: _blendFuture,
      builder: (context, snapshot) {
        final count = snapshot.data?.incoming.length ?? 0;
        return Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
            color: Color(0xFF4A4F5C),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            key: const ValueKey('pending-blends-action'),
            tooltip: 'Pending blends',
            onPressed: _openPendingBlends,
            icon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              child: const AppIcon(
                Icons.notifications_none,
                size: 28,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlaylistList() {
    return FutureBuilder(
      future: _playlistsFuture,
      builder: (context, snapshot) {
        // Refreshes keep the current list; the pull-to-refresh
        // indicator already shows that loading is happening.
        if (!snapshot.hasData && !snapshot.hasError) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text(userFacingError(snapshot.error)));
        }

        final playlists = snapshot.data ?? ["Error"];
        final visiblePlaylists = playlists.where((playlist) {
          final date = DateTime.parse(playlist['date'] as String).toLocal();
          return !_removedPlaylistIds.contains(playlist['id']) &&
              !isCalendarDayBefore(date);
        }).toList();
        if (visiblePlaylists.isEmpty) {
          return Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No playlists yet. Tap + to create one.'),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(visiblePlaylists.length, (index) {
            final playlistId = visiblePlaylists[index]["id"] as String;
            var playlistDate = DateTime.parse(visiblePlaylists[index]["date"])
                .toLocal();

            String formattedDate = DateFormat("d MMMM").format(playlistDate);

            final colors = Theme.of(context).colorScheme;
            return AppearTransition(
              key: ValueKey(playlistId),
              animate: _restoredPlaylistIds.contains(playlistId),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (index > 0)
                    Divider(thickness: 1, color: colors.outlineVariant),
                  // Swipe left to delete: the destructive
                  // action on the trailing edge, as on iOS.
                  SwipeActionTile(
                    key: ValueKey('swipe-$playlistId'),
                    left: SwipeAction(
                      icon: Icons.delete_outline,
                      label: 'Delete',
                      color: colors.error,
                      confirm: () => confirmPlaylistDelete(context),
                      onSwiped: () => _deletePlaylist(playlistId),
                    ),
                    child: Builder(
                      builder: (context) {
                        final playlistTimeRange =
                            (visiblePlaylists[index]['time_range']
                                as Map<String, DateTime?>?) ??
                            const <String, DateTime?>{};
                        final earliestStart =
                            playlistTimeRange["earliest_start_time"];
                        final latestEnd = playlistTimeRange["latest_end_time"];

                        return Padding(
                          padding: const EdgeInsets.all(12),
                          child: ListTile(
                            // Subtitle is name + time range; a
                            // two-line tile is too short and the
                            // AnimatedSize above clips the rest.
                            isThreeLine: true,
                            onTap: () async {
                              await _openPlaylist(playlistId);
                              if (mounted) _refreshPlaylists();
                            },
                            title: Text(
                              formattedDate,
                              style: Theme.of(context).textTheme.displaySmall!
                                  .apply(fontWeightDelta: 1),
                            ),
                            leading: Padding(
                              padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                              child: AppIcon(
                                Icons.calendar_month,
                                color: Theme.of(context).colorScheme.onSurface,
                                size: 30,
                              ),
                            ),
                            subtitle: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(height: 8),
                                Text(
                                  visiblePlaylists[index]["playlist_name"],
                                  style: Theme.of(context).textTheme.bodyMedium,
                                  textAlign: TextAlign.left,
                                ),
                                SizedBox(height: 4),
                                Row(
                                  children: [
                                    Text(
                                      earliestStart == null
                                          ? "--"
                                          : DateFormat("HHmm")
                                                .format(earliestStart),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    SizedBox(width: 8),
                                    SizedBox(
                                      width: 10,
                                      child: Divider(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface,
                                        thickness: 1,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      latestEnd == null
                                          ? "--"
                                          : DateFormat("HHmm")
                                                .format(latestEnd),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildBlendContent() {
    return FutureBuilder<BlendHomeData>(
      future: _blendFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData && !snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_errorMessage(snapshot.error)),
              TextButton(
                onPressed: _refreshBlends,
                child: const Text('Try again'),
              ),
              SizedBox(height: 40),
            ],
          );
        }

        final data = snapshot.data ?? const BlendHomeData();
        final upcomingBlends = data.accepted
            .where((connection) => !blendDatesHavePassed(connection))
            .toList();
        if (upcomingBlends.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No active blends. Tap + to start one with a friend.'),
          );
        }

        // The blend cards share one screen copy.
        return GlassGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, connection) in upcomingBlends.indexed) ...[
                if (index > 0) const SizedBox(height: 8),
                AcceptedBlendCard(
                  connection: connection,
                  onTap: () async {
                    await Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) => BlendPage(connection: connection),
                      ),
                    );
                    // It may have been deleted there.
                    await routeTransitionsSettled();
                    if (mounted) _refreshBlends();
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
