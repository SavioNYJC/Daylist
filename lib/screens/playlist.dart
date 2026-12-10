import 'dart:async';

import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/components/day_completion_progress_bar.dart';
import 'package:daylist/components/floating_list_item.dart';
import 'package:daylist/components/new_event_sheet.dart';
import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/components/playlist_event_tile.dart';
import 'package:daylist/screens/now_playing_view.dart';
import 'package:daylist/services/playlist_event_service.dart';
import 'package:daylist/transitions/slide_up.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:daylist/utils/themes.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:intl/intl.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

export 'package:daylist/services/playlist_event_service.dart'
    show isEventOverdue;

class Playlist extends StatefulWidget {
  const Playlist({super.key, required this.playlistId});

  final String playlistId;

  @override
  State<Playlist> createState() => _PlaylistState();
}

class _PlaylistState extends State<Playlist> {
  late final _service = PlaylistEventService(widget.playlistId);
  late Future<void> _eventsFuture;

  DateTime? _playlistDate;
  List<EventRow> _loadedEvents = [];
  final Set<String> _completedEventIds = {};
  final Set<String> _pendingCompletionEventIds = {};

  // Now playing
  String? _nowPlayingEventId;
  Timer? _nowPlayingTimer;

  // Reordering
  bool _isEditingOrder = false;
  bool _isSavingOrder = false;
  List<EventRow>? _draftEventOrder;
  final Map<String, Duration> _draftEventDurations = {};
  DateTime? _draftOrderStartTime;

  // Deleting
  final Set<String> _pendingDeleteEventIds = {};
  final Set<String> _collapsingEventIds = {};
  final Set<String> _removedEventIds = {};

  // Layout
  final Map<String, GlobalKey> _eventKeys = {};
  final Map<String, GlobalKey<FloatingListItemState>> _floatingItemKeys = {};
  final ScrollController _eventScrollController = ScrollController();
  final GlobalKey _bottomBarKey = GlobalKey();
  double _bottomBarHeight = 0;
  String? _floatingEventId;

  @override
  void initState() {
    super.initState();
    _eventsFuture = _loadEvents();
  }

  @override
  void dispose() {
    _eventScrollController.dispose();
    _nowPlayingTimer?.cancel();
    super.dispose();
  }

  List<EventRow> get _visibleEvents => _loadedEvents
      .where((event) => !_removedEventIds.contains(event['id']))
      .toList();

  void _showError(Object error, [String prefix = '']) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$prefix${userFacingError(error)}')),
      );
  }

  // ---------------------------------------------------------------- loading

  Future<void> _loadEvents() async {
    _nowPlayingTimer?.cancel();
    final (date, loaded) = await (
      _service.loadPlaylistDate(),
      _service.loadEvents(),
    ).wait;
    // Building the list mid-slide makes the page transition stutter, so the
    // data is applied once the route has finished animating in.
    await _routeTransitionDone();
    if (!mounted) return;
    setState(() {
      _playlistDate = date;
      _completedEventIds
        ..clear()
        ..addAll(loaded.completedIds);
      _loadedEvents = loaded.events;
      _nowPlayingEventId = _eventIdForNow();
    });
    _scheduleNowPlayingUpdate();
  }

  Future<void> _routeTransitionDone() async {
    if (!mounted) return;
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || !animation.isAnimating) return;
    final done = Completer<void>();
    void listener(AnimationStatus status) {
      if (status.isAnimating) return;
      animation.removeStatusListener(listener);
      done.complete();
    }

    animation.addStatusListener(listener);
    await done.future;
  }

  void _refreshEvents() {
    setState(() {
      _eventsFuture = _loadEvents();
    });
  }

  // ------------------------------------------------------------- completion

  /// Marks the event done (or undone) straight away so the animation plays,
  /// then saves; the change is rolled back if the save fails.
  Future<bool> _toggleEventCompletion(String eventId) async {
    if (!_pendingCompletionEventIds.add(eventId)) {
      return _completedEventIds.contains(eventId);
    }
    final completed = !_completedEventIds.contains(eventId);
    void apply(bool value) => setState(
      () => value
          ? _completedEventIds.add(eventId)
          : _completedEventIds.remove(eventId),
    );

    apply(completed);
    try {
      await _service.setEventCompleted(eventId, completed);
      return completed;
    } catch (error) {
      debugPrint('Updating event completion failed: $error');
      if (mounted) apply(!completed);
      _showError(error);
      return !completed;
    } finally {
      _pendingCompletionEventIds.remove(eventId);
    }
  }

  // ---------------------------------------------------------------- editing

  Future<void> _saveEventDetails(
    String eventId,
    String eventName, {
    required String? description,
    required String? location,
    required int iconCodepoint,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    await _service.saveEventDetails(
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
      final event = _loadedEvents.firstWhere((e) => e['id'] == eventId);
      event['event_name'] = eventName;
      event['description'] = description;
      event['location'] = location;
      event['icon_codepoint'] = iconCodepoint;
      event['start_time'] = startTime.toUtc().toIso8601String();
      event['end_time'] = endTime.toUtc().toIso8601String();
      _loadedEvents = eventsInChronologicalOrder(_loadedEvents);
    });
  }

  Future<void> _deleteEvent(String eventId) async {
    if (!_pendingDeleteEventIds.add(eventId)) return;
    _setFloatingEvent(eventId, false);

    try {
      await _service.removeFromPlaylist(eventId);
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
      _showError(error);
    } finally {
      _pendingDeleteEventIds.remove(eventId);
    }
  }

  Future<void> _createEvent() async {
    final created = await showNewEventSheet(
      context,
      playlistId: widget.playlistId,
      initialDate: _playlistDate,
      position: _service.nextPosition(_visibleEvents),
    );
    if (created && mounted) _refreshEvents();
  }

  // ------------------------------------------------------------- reordering

  void _startEditingOrder() {
    if (_isSavingOrder) return;
    final events = _visibleEvents;
    if (events.isEmpty) return;

    setState(() {
      _draftEventOrder = [for (final event in events) EventRow.of(event)];
      _draftEventDurations
        ..clear()
        ..addAll({
          for (final event in events)
            event['id'] as String: eventEnd(event)
                .difference(eventStart(event)),
        });
      _draftOrderStartTime = eventStart(events.first);
      _isEditingOrder = true;
    });
  }

  void _stopEditingOrder() {
    _isEditingOrder = false;
    _draftEventOrder = null;
    _draftEventDurations.clear();
    _draftOrderStartTime = null;
  }

  void _reorderEvent(int oldIndex, int newIndex) {
    final draft = _draftEventOrder;
    if (!_isEditingOrder || _isSavingOrder || draft == null) return;

    setState(() {
      draft.insert(
        newIndex.clamp(0, draft.length - 1),
        draft.removeAt(oldIndex),
      );
      // Rebuild from the durations captured when editing began so repeated
      // drags never use already-shifted times as their source values.
      var nextStart = _draftOrderStartTime!;
      for (final event in draft) {
        event['start_time'] = nextStart.toUtc().toIso8601String();
        nextStart = nextStart.add(_draftEventDurations[event['id']]!);
        event['end_time'] = nextStart.toUtc().toIso8601String();
      }
    });
  }

  Future<void> _saveEventOrder() async {
    final events = _draftEventOrder;
    if (events == null || _isSavingOrder) return;

    setState(() => _isSavingOrder = true);
    try {
      await _service.saveOrder(events);
      if (!mounted) return;
      setState(() {
        _loadedEvents = [for (final event in events) EventRow.of(event)];
        _stopEditingOrder();
      });
      _refreshEvents();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Playlist order saved.')));
    } catch (error) {
      debugPrint('Saving playlist order failed: $error');
      _showError(error, 'Could not save playlist order. ');
    } finally {
      if (mounted) setState(() => _isSavingOrder = false);
    }
  }

  bool get _hasUnsavedOrder {
    final draft = _draftEventOrder;
    if (!_isEditingOrder || draft == null) return false;
    return !listEquals(
      [for (final event in _visibleEvents) event['id']],
      [for (final event in draft) event['id']],
    );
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
    setState(_stopEditingOrder);
    Navigator.of(context).pop();
  }

  // ------------------------------------------------------------ now playing

  String? _eventIdForNow() {
    final now = DateTime.now();
    for (final event in _visibleEvents) {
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
    for (final event in _visibleEvents) {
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
      final eventId = _eventIdForNow();
      // Also rebuilds so ended events lose their tap-to-complete icon.
      setState(() => _nowPlayingEventId = eventId);
      _scheduleNowPlayingUpdate();
    });
  }

  void _stepNowPlaying(int step) {
    final events = _visibleEvents;
    if (events.isEmpty) return;
    final currentIndex = events.indexWhere(
      (event) => event['id'] == _nowPlayingEventId,
    );
    final nextIndex = (currentIndex + step).clamp(0, events.length - 1);
    setState(() => _nowPlayingEventId = events[nextIndex]['id'] as String);
  }

  void _selectNowPlayingEvent(String eventId) {
    if (_nowPlayingEventId != eventId) {
      setState(() => _nowPlayingEventId = eventId);
    }
  }

  Future<void> _scrollToEvent(String eventId) async {
    final eventContext = _eventKeys[eventId]?.currentContext;
    if (eventContext == null || !eventContext.mounted) return;
    await Scrollable.ensureVisible(
      eventContext,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      alignment: 0.25,
    );
  }

  void _openNowPlaying(
    EventRow event, {
    required bool isEditing,
    required String heroTag,
    required String nameHeroTag,
    required String iconHeroTag,
    Color? cardColor,
  }) {
    Navigator.of(context).push(
      slideUpRoute(
        NowPlayingView(
          events: _visibleEvents,
          initialEventId: event['id'] as String,
          completedEventIds: _completedEventIds,
          onToggleCompletion: _toggleEventCompletion,
          onSaveEventDetails: _saveEventDetails,
          onEventSelected: _selectNowPlayingEvent,
          startTime: eventStart(event),
          endTime: eventEnd(event),
          isEditing: isEditing,
          heroTag: heroTag,
          eventNameHeroTag: nameHeroTag,
          eventIconHeroTag: iconHeroTag,
          heroCardColor: cardColor,
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- layout

  void _setFloatingEvent(String eventId, bool isFloating) {
    if (!isFloating && _floatingEventId != eventId) return;
    final nextEventId = isFloating ? eventId : null;
    if (_floatingEventId != nextEventId) {
      setState(() => _floatingEventId = nextEventId);
    }
  }

  /// The list scrolls underneath the bottom controls, so it is padded by
  /// their current height to keep the last event reachable.
  void _measureBottomBar() {
    if (!mounted) return;
    final height = _bottomBarKey.currentContext?.size?.height ?? 0;
    if (height != _bottomBarHeight) setState(() => _bottomBarHeight = height);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureBottomBar());

    return PopScope(
      canPop: !_hasUnsavedOrder && !_isSavingOrder,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSavingOrder) _confirmDiscardOrder();
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: CustomAppbar(
          title: "Today's playlist",
          subtitle: _playlistDate == null
              ? null
              : DateFormat('dd MMMM').format(_playlistDate!),
          translucent: true,
          action: LiquidGlassLens(child: _buildOrderButton(context)),
        ),
        body: FutureBuilder(
          future: _eventsFuture,
          builder: (context, snapshot) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _buildBody(context, snapshot),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AsyncSnapshot<void> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting &&
        _loadedEvents.isEmpty) {
      return const Center(
        key: ValueKey('loading'),
        child: CircularProgressIndicator(),
      );
    }
    if (snapshot.hasError) {
      return Center(
        key: const ValueKey('error'),
        child: Text('Error: ${userFacingError(snapshot.error!)}'),
      );
    }

    // Already includes the app bar height (extendBodyBehindAppBar).
    final topInset = MediaQuery.paddingOf(context).top + 10;
    final visibleEvents = _visibleEvents;
    return Stack(
      key: const ValueKey('events'),
      children: [
        Positioned.fill(
          child: Row(
            children: [
              Expanded(child: _buildEventList(context, topInset)),
              _buildProgressBar(visibleEvents, topInset),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: NotificationListener<SizeChangedLayoutNotification>(
            onNotification: (_) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _measureBottomBar(),
              );
              return true;
            },
            child: SizeChangedLayoutNotifier(
              child: KeyedSubtree(
                key: _bottomBarKey,
                child: _buildBottomControls(context, visibleEvents),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderButton(BuildContext context) {
    return IconButton(
      tooltip: _isEditingOrder ? 'Save event order' : 'Edit event order',
      onPressed: _isSavingOrder || (!_isEditingOrder && _loadedEvents.isEmpty)
          ? null
          : _isEditingOrder
          ? _saveEventOrder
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
    );
  }

  Widget _buildEventList(BuildContext context, double topInset) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final displayedEvents = _isEditingOrder
        ? _draftEventOrder ?? _visibleEvents
        : _visibleEvents;

    return ScrollbarTheme(
      data: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          isDarkMode ? daylistDarkBlue : daylistPastelBlue,
        ),
        thickness: const WidgetStatePropertyAll(10.0),
        radius: const Radius.circular(12),
      ),
      child: ReorderableListView.builder(
        scrollController: _eventScrollController,
        padding: EdgeInsets.only(top: topInset, bottom: _bottomBarHeight + 10),
        buildDefaultDragHandles: false,
        onReorderItem: _reorderEvent,
        proxyDecorator: _liftedProxy,
        itemCount: displayedEvents.length,
        itemBuilder: (context, index) {
          final event = displayedEvents[index];
          final eventId = event['id'] as String;
          final tile = PlaylistEventTile(
            event: event,
            index: index,
            floatingItemKey: _floatingItemKeys.putIfAbsent(
              eventId,
              GlobalKey<FloatingListItemState>.new,
            ),
            isEditingOrder: _isEditingOrder,
            isCompleted: _completedEventIds.contains(eventId),
            isOverdue: isEventOverdue(
              event,
              completedEventIds: _completedEventIds,
            ),
            onToggleCompletion: () => _toggleEventCompletion(eventId),
            onOpen:
                ({
                  required isEditing,
                  required heroTag,
                  required nameHeroTag,
                  required iconHeroTag,
                  cardColor,
                }) => _openNowPlaying(
                  event,
                  isEditing: isEditing,
                  heroTag: heroTag,
                  nameHeroTag: nameHeroTag,
                  iconHeroTag: iconHeroTag,
                  cardColor: cardColor,
                ),
            onDelete: () => _deleteEvent(eventId),
            onFloatingChanged: (isFloating) =>
                _setFloatingEvent(eventId, isFloating),
          );

          final isCollapsing = _collapsingEventIds.contains(eventId);
          return KeyedSubtree(
            key: ValueKey(eventId),
            child: _EntranceTransition(
              index: index,
              child: KeyedSubtree(
                key: _eventKeys.putIfAbsent(eventId, GlobalKey.new),
                child: AnimatedOpacity(
                  opacity: isCollapsing ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: AnimatedSize(
                    alignment: Alignment.topCenter,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOutCubic,
                    child: isCollapsing
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: tile,
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The drag proxy is captured at drag start, so the lifted look must be
  /// applied here, not via setState.
  Widget _liftedProxy(Widget child, int index, Animation<double> animation) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(animation.value);
        // Inset before scaling so the enlarged card and its border stay
        // inside the screen.
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 14 * t),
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
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: colors.primary.withValues(alpha: t),
                  width: 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressBar(List<EventRow> visibleEvents, double topInset) {
    return AnimatedContainer(
      width: _isEditingOrder ? 0 : 72,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: 72,
        maxWidth: 72,
        child: Padding(
          padding: EdgeInsets.only(
            left: 8,
            top: topInset,
            bottom: _bottomBarHeight + 20,
          ),
          child: AnimatedSlide(
            offset: _isEditingOrder ? const Offset(1, 0) : Offset.zero,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: DayCompletionProgressBar(
              events: visibleEvents,
              completedEventIds: _completedEventIds,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls(
    BuildContext context,
    List<EventRow> visibleEvents,
  ) {
    EventRow? nowPlaying;
    for (final event in visibleEvents) {
      if (event['id'] == _nowPlayingEventId) nowPlaying = event;
    }
    final nowPlayingId = nowPlaying?['id'] as String?;

    final hidden = _isEditingOrder;
    return IgnorePointer(
      ignoring: hidden,
      child: AnimatedOpacity(
        opacity: hidden ? 0 : 1,
        duration: const Duration(milliseconds: 250),
        child: AnimatedSlide(
          offset: hidden
              ? const Offset(0, 1.1)
              : _floatingEventId == null
              ? Offset.zero
              : const Offset(0, 0.6),
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: LiquidGlassButton(
                    height: 72,
                    style: glassButtonStyle,
                    onPressed: _createEvent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 20,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppIcon(Icons.add, size: 30),
                          const SizedBox(width: 10),
                          Text(
                            'New',
                            style: Theme.of(context).textTheme.displayMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              NowPlayingCard(
                heroTag: nowPlayingId == null
                    ? null
                    : 'now-playing-card-$nowPlayingId',
                eventNameHeroTag: nowPlayingId == null
                    ? null
                    : 'now-playing-card-event-name-$nowPlayingId',
                eventIconHeroTag: nowPlayingId == null
                    ? null
                    : 'now-playing-card-icon-$nowPlayingId',
                eventName: nowPlaying?['event_name'] as String?,
                eventIcon: nowPlaying == null
                    ? null
                    : eventIconForCodepoint(
                        nowPlaying['icon_codepoint'] as int?,
                      ),
                startTime: nowPlaying == null ? null : eventStart(nowPlaying),
                endTime: nowPlaying == null ? null : eventEnd(nowPlaying),
                onPrevious: visibleEvents.length > 1
                    ? () => _stepNowPlaying(-1)
                    : null,
                onNext: visibleEvents.length > 1
                    ? () => _stepNowPlaying(1)
                    : null,
                onOpenEvent: nowPlayingId == null
                    ? null
                    : () => _scrollToEvent(nowPlayingId),
                onTap: nowPlaying == null
                    ? null
                    : () => _openNowPlaying(
                        nowPlaying!,
                        isEditing: false,
                        heroTag: 'now-playing-card-$nowPlayingId',
                        nameHeroTag:
                            'now-playing-card-event-name-$nowPlayingId',
                        iconHeroTag: 'now-playing-card-icon-$nowPlayingId',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts list rows in on first build, one after another.
/// Rows that are already on screen keep their state, so this plays once.
class _EntranceTransition extends StatelessWidget {
  const _EntranceTransition({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Later rows start a little later; capped so long lists don't drag.
    final delay = (index.clamp(0, 8) * 0.07).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + (delay * 1000).round()),
      curve: Interval(delay / (0.32 + delay), 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}
