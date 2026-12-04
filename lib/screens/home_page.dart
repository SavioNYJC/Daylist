import 'dart:async';

import 'package:daylist/components/accepted_blend_card.dart';
import 'package:daylist/components/home_quick_action_button.dart';
import 'package:daylist/utils/add_content.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/components/homeappbar.dart';
import 'package:daylist/screens/blend_page.dart';
import 'package:daylist/screens/create_blend_dialog.dart';
import 'package:daylist/screens/pending_blends_page.dart';
import 'package:daylist/screens/playlist.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/utils/calendar_date.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:daylist/utils/themes.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:daylist/utils/user_facing_error.dart';
import 'package:daylist/components/app_icon.dart';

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
    this.iconCodepoint,
  });

  final String name;
  final String playlistId;
  final int? iconCodepoint;
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.blendLoader,
    this.blendCreator,
    this.playlistLoader,
    this.activeEventLoader,
    this.supabaseClient,
  });

  final BlendHomeLoader? blendLoader;
  final BlendInvitationCreator? blendCreator;
  final HomePlaylistLoader? playlistLoader;
  final HomeActiveEventLoader? activeEventLoader;
  final SupabaseClient? supabaseClient;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<BlendHomeData> _blendFuture = _loadBlends();
  late Future<List<dynamic>> _playlistsFuture = _loadPlaylists();
  late Future<bool> _hasPlaylistForTodayFuture = _playlistsFuture.then(
    _hasPlaylistForToday,
  );
  Timer? _activeEventRefreshTimer;
  // Reload when the app comes back to the foreground, e.g. after a friend
  // accepted a blend while it was in the background.
  late final AppLifecycleListener _lifecycleListener = AppLifecycleListener(
    onResume: () => _refreshAll(),
  );
  HomeActiveEvent? _activeEvent;
  bool _isLoadingActiveEvent = true;
  bool _activeEventLoadFailed = false;
  bool _isActionMenuOpen = false;
  bool _isInviting = false;

  BlendService get _blendService => BlendService(Supabase.instance.client);

  SupabaseClient get supabase =>
      widget.supabaseClient ?? Supabase.instance.client;
  final Map<String, Future<Map<String, DateTime?>>> _playlistTimeRangeFutures =
      {};
  final Set<String> _pendingDeletePlaylistIds = {};
  final Set<String> _collapsingPlaylistIds = {};
  final Set<String> _removedPlaylistIds = {};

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
        .order('date', ascending: true);
    return List<dynamic>.from(rows);
  }

  bool _hasPlaylistForToday(List<dynamic> playlists) {
    final today = DateTime.now();
    return playlists.any((playlist) {
      final date = DateTime.parse(playlist['date'] as String);
      return isSameCalendarDay(date, today);
    });
  }

  Future<HomeActiveEvent?> _loadActiveEvent() async {
    if (widget.activeEventLoader case final loader?) return loader();

    final now = DateTime.now();
    final nowUtc = now.toUtc().toIso8601String();
    final rows = await supabase
        .from('events')
        .select(
          'event_name, icon_codePoint, start_time, end_time, '
          'playlist_items!inner(playlist_id)',
        )
        .lte('start_time', nowUtc)
        .gt('end_time', nowUtc)
        .order('start_time', ascending: false)
        .limit(1);

    if (rows.isEmpty) return null;
    final row = rows.first;
    final playlistItems = row['playlist_items'] as List<dynamic>;
    if (playlistItems.isEmpty) return null;

    return HomeActiveEvent(
      name: row['event_name'] as String,
      playlistId: playlistItems.first['playlist_id'] as String,
      iconCodepoint: row['icon_codePoint'] as int?,
    );
  }

  void _openPlaylist(String playlistId) {
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => Playlist(playlistId: playlistId),
      ),
    );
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

  Future<Map<String, DateTime?>> _playlistTimeRangeFuture(String playlistId) =>
      _playlistTimeRangeFutures.putIfAbsent(
        playlistId,
        () => getPlaylistTimeRange(playlistId),
      );

  void _refreshPlaylists() {
    setState(() {
      _playlistTimeRangeFutures.clear();
      _removedPlaylistIds.clear();
      _playlistsFuture = _loadPlaylists();
      _hasPlaylistForTodayFuture = _playlistsFuture.then(_hasPlaylistForToday);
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
      _refreshActiveEvent(),
    ]);
  }

  Future<void> _refreshActiveEvent() async {
    try {
      final activeEvent = await _loadActiveEvent();
      if (!mounted) return;
      setState(() {
        _activeEvent = activeEvent;
        _isLoadingActiveEvent = false;
        _activeEventLoadFailed = false;
      });
    } catch (error) {
      debugPrint('Loading the active event failed: $error');
      if (!mounted) return;
      setState(() {
        _isLoadingActiveEvent = false;
        _activeEventLoadFailed = true;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _lifecycleListener;
    _refreshActiveEvent();
    _activeEventRefreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshActiveEvent(),
    );
  }

  @override
  void dispose() {
    _activeEventRefreshTimer?.cancel();
    _lifecycleListener.dispose();
    super.dispose();
  }

  String _errorMessage(Object? error) {
    if (error is BlendServiceException) return error.message;
    if (error is PostgrestException && error.code == '23505') {
      return 'There is already an invitation or blend with this person.';
    }
    return userFacingError(error);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
  }

  Future<void> _inviteBlend() async {
    _closeActionMenu();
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
    } on PostgrestException catch (error) {
      debugPrint('Sending blend invitation failed: $error');
      if (mounted) _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _isInviting = false);
    }
  }

  void _closeActionMenu() {
    if (_isActionMenuOpen) {
      setState(() => _isActionMenuOpen = false);
    }
  }

  void _openNewPlaylist() {
    final TextEditingController nameFieldController = TextEditingController();
    final TextEditingController dateFieldController = TextEditingController();
    DateTime? selectedEventDate;

    _closeActionMenu();

    // Show action sheet to create new playlist

    showModalBottomSheet(
      backgroundColor: Theme.of(context).colorScheme.surface,
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return AnimatedPadding(
          duration: const Duration(milliseconds: 200),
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
                    "Create new playlist",
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                SizedBox(height: 10),
                TextField(
                  controller: nameFieldController,
                  decoration: InputDecoration(
                    hintText: "Name",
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

                SizedBox(height: 10),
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
                SizedBox(height: 20),

                LiquidGlassButton(
                  height: 64,
                  width: MediaQuery.of(context).size.width - 40,
                  style: glassButtonStyle,
                  child: Text(
                    "Create",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  onPressed: () async {
                    var navigator = Navigator.of(context);
                    final user = supabase.auth.currentUser;
                    final eventDate = selectedEventDate;

                    // Create event and store in database
                    if (user == null) {
                      throw StateError(
                        'You must be signed in to create a playlist',
                      );
                    }

                    if (eventDate == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Select a valid date.')),
                      );
                      return;
                    }
                    // Create playlist

                    await addPlaylistData(
                      playlistName: nameFieldController.text,
                      date: selectedEventDate!,
                    );

                    if (!mounted) return;
                    _refreshPlaylists();
                    navigator.pop();

                    nameFieldController.text = "";
                    dateFieldController.text = "";
                  },
                ),
                SizedBox(height: 60),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openPendingBlends() async {
    _closeActionMenu();
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => PendingBlendsPage(blendLoader: widget.blendLoader),
      ),
    );
    // Invitations may have been accepted or declined there.
    if (mounted) _refreshBlends();
  }

  void _openBlendPreview() {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final connection = BlendConnection(
      user1Id: 'preview-you',
      user2Id: 'preview-edward',
      otherUserId: 'preview-edward',
      otherUsername: 'Edward',
      status: 'accepted',
      isIncoming: false,
      selectedDates: [day],
      description: 'A sample blend to preview the page.',
    );
    final previewData = BlendDayData(
      day: day,
      myEvents: [
        ScheduleEvent(
          name: 'Travel to school',
          startTime: day.add(const Duration(hours: 8)),
          endTime: day.add(const Duration(hours: 9)),
        ),
        ScheduleEvent(
          name: 'Work on Daylist',
          startTime: day.add(const Duration(hours: 10)),
          endTime: day.add(const Duration(hours: 12)),
        ),
      ],
      otherEvents: [
        ScheduleEvent(
          name: 'Study physics',
          startTime: day.add(const Duration(hours: 9)),
          endTime: day.add(const Duration(hours: 10)),
        ),
      ],
    );
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => BlendPage(
          connection: connection,
          dayLoader: (connection, selectedDay) async => previewData,
        ),
      ),
    );
  }

  Future<void> _deletePlaylist(String playlistId) async {
    if (!_pendingDeletePlaylistIds.add(playlistId)) return;

    try {
      await supabase.from('playlists').delete().eq('id', playlistId);
      if (!mounted) return;

      setState(() => _collapsingPlaylistIds.add(playlistId));
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      setState(() {
        _collapsingPlaylistIds.remove(playlistId);
        _removedPlaylistIds.add(playlistId);
      });
      _showMessage('Playlist deleted.');
    } catch (error) {
      debugPrint('Deleting playlist failed: $error');
      if (mounted) _showMessage(userFacingError(error));
    } finally {
      _pendingDeletePlaylistIds.remove(playlistId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HomeAppBar(
        title: 'My Mix',
        titleSize: 'large',
        activeEventName: _activeEvent?.name,
        hasPlaylistForToday: _hasPlaylistForTodayFuture,
        activeEventIcon: _activeEvent == null
            ? null
            : eventIconForCodepoint(_activeEvent!.iconCodepoint),
        activeEventLoading: _isLoadingActiveEvent,
        activeEventError: _activeEventLoadFailed,
        onActiveEventTap: _activeEvent == null
            ? null
            : () => _openPlaylist(_activeEvent!.playlistId),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _buildActionMenu(),
      bottomNavigationBar: Material(
        key: const ValueKey('home-blends-panel'),
        elevation: 8,
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Divider(
                height: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Blends',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    _buildBlendContent(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
          child: RefreshIndicator(
            onRefresh: _refreshAll,
            child: ListView(
              // Always scrollable so pull-to-refresh works on short content.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
              children: [
                Text(
                  'Upcoming playlists',
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.left,
                ),
                const SizedBox(height: 10),
                const Divider(),
                FutureBuilder(
                  future: _playlistsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text('Error: ${snapshot.error}'));
                    }

                    final playlists = snapshot.data ?? ["Error"];
                    final visiblePlaylists = playlists.where((playlist) {
                      final date = DateTime.parse(playlist['date'] as String);
                      return !_removedPlaylistIds.contains(playlist['id']) &&
                          !isCalendarDayBefore(date);
                    }).toList();
                    if (visiblePlaylists.isEmpty) {
                      return Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'No playlists yet. Use the + menu to create a playlist',
                        ),
                      );
                    }

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: List<Widget>.generate(visiblePlaylists.length, (
                        index,
                      ) {
                        final playlistId =
                            visiblePlaylists[index]["id"] as String;
                        var playlistDate = DateTime.parse(
                          visiblePlaylists[index]["date"],
                        );

                        String formattedDate = DateFormat("d MMMM")
                            .format(playlistDate);

                        return AnimatedSize(
                          key: ValueKey(playlistId),
                          alignment: Alignment.topCenter,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                          child: _collapsingPlaylistIds.contains(playlistId)
                              ? const SizedBox.shrink()
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (index > 0)
                                      Divider(
                                        thickness: 1,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outlineVariant,
                                      ),
                                    FutureBuilder<Map<String, DateTime?>>(
                                      future: _playlistTimeRangeFuture(
                                        playlistId,
                                      ),
                                      builder: (context, timeRangeSnapshot) {
                                        if (timeRangeSnapshot.connectionState ==
                                            ConnectionState.waiting) {
                                          return const Padding(
                                            padding: EdgeInsets.all(10),
                                            child: Center(
                                              child:
                                                  CircularProgressIndicator(),
                                            ),
                                          );
                                        }
                                        if (timeRangeSnapshot.hasError) {
                                          return Padding(
                                            padding: const EdgeInsets.all(10),
                                            child: Text(
                                              'Error loading playlist time: '
                                              '${timeRangeSnapshot.error}',
                                            ),
                                          );
                                        }

                                        final playlistTimeRange =
                                            timeRangeSnapshot.data!;
                                        final earliestStart =
                                            playlistTimeRange["earliest_start_time"];
                                        final latestEnd =
                                            playlistTimeRange["latest_end_time"];

                                        return Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: ListTile(
                                            trailing: SizedBox(
                                              width: 48,
                                              height: 48,
                                              child: IconButton(
                                                onPressed: () =>
                                                    _deletePlaylist(playlistId),
                                                icon: AppIcon(
                                                  Icons.delete,
                                                  size: 30,
                                                  color: Color(0xffff3b30),
                                                ),
                                              ),
                                            ),
                                            onTap: () async {
                                              await Navigator.of(
                                                context,
                                              ).push<void>(
                                                CupertinoPageRoute<void>(
                                                  builder: (context) =>
                                                      Playlist(
                                                        playlistId: playlistId,
                                                      ),
                                                ),
                                              );
                                              if (mounted) _refreshPlaylists();
                                            },
                                            title: Text(
                                              formattedDate,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .displayMedium!
                                                  .apply(fontWeightDelta: 1),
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
                                                Icons.calendar_month,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurface,
                                                size: 30,
                                              ),
                                            ),
                                            subtitle: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                SizedBox(height: 10),
                                                Text(
                                                  visiblePlaylists[index]["playlist_name"],
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodyMedium,
                                                  textAlign: TextAlign.left,
                                                ),
                                                SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    Text(
                                                      earliestStart == null
                                                          ? "--"
                                                          : DateFormat("HHmm")
                                                                .format(
                                                                  earliestStart,
                                                                ),
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodyMedium,
                                                    ),
                                                    SizedBox(width: 6),
                                                    SizedBox(
                                                      width: 10,
                                                      child: Divider(
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurface,
                                                        thickness: 1,
                                                      ),
                                                    ),
                                                    SizedBox(width: 6),
                                                    Text(
                                                      latestEnd == null
                                                          ? "--"
                                                          : DateFormat(
                                                              "HHmm",
                                                            ).format(latestEnd),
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
                                  ],
                                ),
                        );
                      }),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionMenu() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomLeft,
          child: _isActionMenuOpen
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    QuickActionButton(
                      key: const ValueKey('new-playlist-action'),
                      label: 'New playlist',
                      icon: Icons.playlist_add,
                      onTap: _openNewPlaylist,
                    ),
                    QuickActionButton(
                      key: const ValueKey('pending-blends-action'),
                      label: 'Pending blends',
                      icon: Icons.notifications_none,
                      onTap: _openPendingBlends,
                    ),
                    QuickActionButton(
                      key: const ValueKey('new-blend-action'),
                      label: 'New blend',
                      icon: Icons.add,
                      onTap: _isInviting ? null : _inviteBlend,
                    ),
                  ],
                )
              : const SizedBox(width: 1, height: 0),
        ),
        const SizedBox(height: 10),
        FloatingActionButton(
          tooltip: _isActionMenuOpen
              ? 'Close quick actions'
              : 'Open quick actions',
          onPressed: () =>
              setState(() => _isActionMenuOpen = !_isActionMenuOpen),
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          elevation: 5,
          shape: CircleBorder(
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
              width: 1.2,
            ),
          ),
          child: _isInviting
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : SizedBox(
                  width: 56,
                  height: 56,
                  child: AnimatedRotation(
                    turns: _isActionMenuOpen ? 0.125 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeInOut,
                    child: const AppIcon(Icons.add, size: 28),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildBlendContent() {
    return FutureBuilder<BlendHomeData>(
      future: _blendFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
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
              if (kDebugMode) _previewButton(),
            ],
          );
        }

        final data = snapshot.data ?? const BlendHomeData();
        final upcomingBlends = data.accepted
            .where((connection) => !blendDatesHavePassed(connection))
            .toList();
        if (upcomingBlends.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No active Blends. Use the + menu to create a blend with someone',
                ),
              ),
              if (kDebugMode) _previewButton(),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 160,
              child: ListView.separated(
                itemCount: upcomingBlends.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final connection = upcomingBlends[index];
                  return AcceptedBlendCard(
                    connection: connection,
                    onTap: () {
                      Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => BlendPage(connection: connection),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            if (kDebugMode) _previewButton(),
          ],
        );
      },
    );
  }

  Widget _previewButton() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: _openBlendPreview,
      icon: const AppIcon(Icons.visibility_outlined),
      label: const Text('Preview sample blend'),
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}
