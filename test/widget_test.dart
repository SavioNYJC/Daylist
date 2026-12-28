import 'package:material_ui/material_ui.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daylist/screens/home_page.dart';
import 'package:daylist/screens/create_blend_dialog.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/components/accepted_blend_card.dart';
import 'package:daylist/screens/archive_blends_page.dart';
import 'package:daylist/screens/archive_playlists_page.dart';
import 'package:daylist/main.dart';
import 'package:daylist/components/event_progress_indicator.dart';
import 'package:daylist/components/day_completion_progress_bar.dart';
import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/components/home_tab_bar.dart';
import 'package:daylist/screens/pending_blends_page.dart';
import 'package:daylist/screens/profile_page.dart';
import 'package:daylist/screens/settings_page.dart';
import 'package:daylist/screens/now_playing_view.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/services/archive_service.dart';
import 'package:daylist/utils/add_content.dart';
import 'package:daylist/utils/app_theme_mode.dart';
import 'package:daylist/utils/themes.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

HomePage _testHomePage({
  BlendHomeLoader? blendLoader,
  BlendInvitationCreator? blendCreator,
  HomePlaylistLoader? playlistLoader,
  HomeActiveEventLoader? activeEventLoader,
}) {
  return HomePage(
    blendLoader: blendLoader ?? () async => const BlendHomeData(),
    blendCreator: blendCreator,
    playlistLoader: playlistLoader ?? () async => <dynamic>[],
    activeEventLoader: activeEventLoader ?? () async => null,
  );
}

Future<void> _openHomeTab(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(ValueKey('home-tab-$name')));
  await tester.pumpAndSettle();
}

class _TestArchiveService extends ArchiveService {
  _TestArchiveService({this.playlists = const [], this.blends = const []})
    : super(
        SupabaseClient(
          'https://example.supabase.co',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final List<Map<String, dynamic>> playlists;
  final List<BlendConnection> blends;
  String? deletedPlaylistId;
  BlendConnection? deletedBlend;

  @override
  Future<List<Map<String, dynamic>>> loadArchivedPlaylists() async => playlists;

  @override
  Future<List<BlendConnection>> loadArchivedBlends() async => blends;

  @override
  Future<void> deletePlaylist(String playlistId) async {
    deletedPlaylistId = playlistId;
  }

  @override
  Future<void> hideBlend(BlendConnection connection) async {
    deletedBlend = connection;
  }
}

void main() {
  testWidgets('playlist date does not overlap the back button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          appBar: CustomAppbar(
            title: "Today's playlist",
            subtitle: '29 November',
          ),
        ),
      ),
    );

    final backButton = tester.getRect(find.byIcon(Icons.chevron_left));
    final date = tester.getRect(find.text('29 November'));
    expect(date.top, greaterThanOrEqualTo(backButton.bottom));
  });

  testWidgets('event progress formats times in device local time', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EventProgressIndicator(
            startTime: DateTime(2026, 11, 28, 8, 45),
            endTime: DateTime(2026, 11, 28, 9, 30),
            clock: () => DateTime(2026, 11, 28, 8, 57),
          ),
        ),
      ),
    );

    expect(find.text('0845'), findsOneWidget);
    expect(find.text('0857'), findsOneWidget);
    expect(find.text('0930'), findsOneWidget);
  });

  testWidgets('past event fills its progress track without a dot', (
    WidgetTester tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EventProgressIndicator(
            startTime: DateTime(2026, 11, 28, 8, 45),
            endTime: DateTime(2026, 11, 28, 9, 30),
            clock: () => DateTime(2026, 11, 28, 10),
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('Event progress')).value,
      '100%',
    );
    semantics.dispose();
  });

  testWidgets('day progress counts completed event duration and can undo', (
    WidgetTester tester,
  ) async {
    final events = [
      {
        'id': 'short-event',
        'start_time': DateTime(2026, 11, 28, 8).toIso8601String(),
        'end_time': DateTime(2026, 11, 28, 8, 30).toIso8601String(),
      },
      {
        'id': 'long-event',
        'start_time': DateTime(2026, 11, 28, 10).toIso8601String(),
        'end_time': DateTime(2026, 11, 28, 11).toIso8601String(),
      },
    ];

    var completedEventIds = <String>{'short-event'};

    Widget buildProgressBar() {
      return MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: DayCompletionProgressBar(
              events: events,
              completedEventIds: completedEventIds,
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildProgressBar());
    expect(find.text('33%'), findsOneWidget);

    completedEventIds = {};
    await tester.pumpWidget(buildProgressBar());
    expect(find.text('0%'), findsOneWidget);
  });

  testWidgets('event details can mark an event done and undo it', (
    WidgetTester tester,
  ) async {
    final completedEventIds = <String>{};
    String? toggledEventId;
    String? selectedEventId;
    String? savedEventName;
    String? savedDescription;
    DateTime? savedStartTime;
    DateTime? savedEndTime;

    Future<bool> toggleCompletion(String eventId) async {
      toggledEventId = eventId;
      if (completedEventIds.add(eventId)) return true;
      completedEventIds.remove(eventId);
      return false;
    }

    await tester.pumpWidget(
      MaterialApp(
        home: NowPlayingView(
          isEditing: false,
          events: [
            {
              'id': 'study',
              'event_name': 'Study',
              'description': 'Read chapter',
              'icon_codePoint': Icons.event.codePoint,
            },
            {
              'id': 'exercise',
              'event_name': 'Exercise',
              'description': 'Go for a run',
              'icon_codePoint': Icons.fitness_center.codePoint,
            },
          ],
          initialEventId: 'study',
          completedEventIds: completedEventIds,
          onToggleCompletion: toggleCompletion,
          onSaveEventDetails:
              (
                eventId,
                eventName, {
                required description,
                required location,
                required iconCodepoint,
                required startTime,
                required endTime,
              }) async {
                expect(eventId, 'exercise');
                savedEventName = eventName;
                savedDescription = description;
                savedStartTime = startTime;
                savedEndTime = endTime;
              },
          onEventSelected: (eventId) => selectedEventId = eventId,
          startTime: DateTime(2026, 1, 1, 9),
          endTime: DateTime(2026, 1, 1, 10),
        ),
      ),
    );

    expect(find.text('Study'), findsOneWidget);
    expect(find.text('Mark as done'), findsOneWidget);
    await tester.tap(find.text('Mark as done'));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);
    expect(toggledEventId, 'study');
    expect(completedEventIds, contains('study'));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as done'), findsOneWidget);
    expect(toggledEventId, 'study');
    expect(completedEventIds, isNot(contains('study')));

    await tester.tap(find.byTooltip('Next playlist item'));
    await tester.pumpAndSettle();
    expect(find.text('Exercise'), findsOneWidget);
    expect(selectedEventId, 'exercise');

    await tester.tap(find.text('Mark as done'));
    await tester.pumpAndSettle();
    expect(toggledEventId, 'exercise');
    expect(completedEventIds, contains('exercise'));

    await tester.tap(find.byTooltip('Edit event details'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(5));
    await tester.enterText(
      find.byKey(const ValueKey('event-title-field')),
      'Updated exercise',
    );
    await tester.enterText(
      find.byKey(const ValueKey('event-notes-field')),
      'Stretch afterward',
    );
    await tester.tap(find.byTooltip('Save event details'));
    await tester.pumpAndSettle();
    expect(savedEventName, 'Updated exercise');
    expect(savedDescription, 'Stretch afterward');
    expect(savedStartTime, DateTime(2026, 1, 1, 9).toUtc());
    expect(savedEndTime, DateTime(2026, 1, 1, 10).toUtc());
    expect(find.text('Updated exercise'), findsOneWidget);
    expect(find.text('Stretch afterward'), findsOneWidget);
  });

  testWidgets('now playing controls navigate the selected playlist item', (
    WidgetTester tester,
  ) async {
    var previousTapped = false;
    var nextTapped = false;
    var opened = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NowPlayingCard(
            eventName: 'Travel to school',
            startTime: DateTime(2026, 11, 28, 8, 45),
            endTime: DateTime(2026, 11, 28, 9, 30),
            onPrevious: () => previousTapped = true,
            onNext: () => nextTapped = true,
            onTap: () => opened++,
          ),
        ),
      ),
    );

    expect(find.text('Travel to school'), findsOneWidget);
    expect(find.text('0845 – 0930'), findsOneWidget);
    final card = tester.getRect(find.byType(NowPlayingCard));
    final bar = tester.getRect(find.byType(LinearProgressIndicator));
    expect(card.width, 460);
    expect(bar.width, card.width);
    expect(bar.bottom, card.bottom);
    expect(
      tester.getCenter(find.byIcon(Icons.play_arrow)).dx,
      greaterThan(tester.getTopRight(find.text('Travel to school')).dx),
    );
    await tester.tap(find.text('Travel to school'));
    expect(opened, 1);
    await tester.tap(find.byIcon(Icons.play_arrow));
    expect(opened, 2);
    await tester.tap(find.byTooltip('Previous playlist item'));
    await tester.tap(find.byTooltip('Next playlist item'));

    expect(previousTapped, isTrue);
    expect(nextTapped, isTrue);
    expect(opened, 2);
  });

  testWidgets('large text gets the card width above the controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: darkAppTheme,
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 288,
              child: NowPlayingCard(
                eventName: 'Travel to school',
                startTime: DateTime(2026, 11, 28, 8, 45),
                endTime: DateTime(2026, 11, 28, 9, 30),
              ),
            ),
          ),
        ),
      ),
    );

    final time = tester.getRect(find.text('0845 – 0930'));
    final play = tester.getRect(find.byIcon(Icons.play_arrow));
    expect(play.top, greaterThan(time.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact progress tracks the selected event and ticks', (
    WidgetTester tester,
  ) async {
    final start = DateTime(2026, 12, 27, 9);
    var now = start.add(const Duration(seconds: 30));
    DateTime clock() => now;
    Future<void> showEvent(DateTime from) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EventProgressIndicator(
            startTime: from,
            endTime: from.add(const Duration(minutes: 2)),
            compact: true,
            clock: clock,
          ),
        ),
      ),
    );
    final track = find.byType(LinearProgressIndicator);
    double? progress() => tester.widget<LinearProgressIndicator>(track).value;

    await showEvent(start);
    expect(tester.getSize(track).height, 4);
    expect(progress(), 0.25);
    now = now.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 30));
    expect(progress(), 0.5);
    await showEvent(start.add(const Duration(hours: 1)));
    expect(progress(), 0);
    await showEvent(start.subtract(const Duration(hours: 1)));
    expect(progress(), 1);
  });

  testWidgets('now playing card shows when no event is active', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: NowPlayingCard(eventName: null))),
    );

    expect(find.text('No event'), findsOneWidget);
    expect(find.text('Now playing'), findsNothing);
    final play = find.widgetWithIcon(IconButton, Icons.play_arrow);
    expect(tester.widget<IconButton>(play).onPressed, isNull);
  });

  testWidgets('home now playing card displays the scheduled active event', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(
          activeEventLoader: () async => const HomeActiveEvent(
            name: 'Travel to school',
            playlistId: 'today-playlist',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Now playing'), findsNothing);
    expect(find.text('Travel to school'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Travel to school')).style?.fontWeight,
      FontWeight.bold,
    );
  });

  testWidgets('home now playing card notes when no events are active', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: _testHomePage(activeEventLoader: () async => null)),
    );
    await tester.pumpAndSettle();

    expect(find.text('No event'), findsOneWidget);
  });

  testWidgets('home now playing card sits above the tab bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: _testHomePage()));
    await tester.pumpAndSettle();

    final card = tester.getRect(find.byType(NowPlayingCard));
    final addButton = tester.getRect(
      find.byKey(const ValueKey('new-playlist-action')),
    );
    final tabBar = tester.getRect(find.byType(HomeTabBar));
    final screen = tester.getSize(find.byType(Scaffold).first);

    expect(tabBar.bottom, screen.height);
    expect(card.bottom, lessThanOrEqualTo(tabBar.top));
    expect(addButton.bottom, lessThan(card.top));
    expect(addButton.right, screen.width - 10);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('home tab bar switches between playlists, blends and settings', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: _testHomePage()));
    await tester.pumpAndSettle();

    expect(find.text('My playlists'), findsOneWidget);
    expect(find.byType(NowPlayingCard), findsOneWidget);

    await _openHomeTab(tester, 'blends');
    expect(find.text('Days you plan with friends'), findsOneWidget);
    expect(find.byType(NowPlayingCard), findsNothing);

    await _openHomeTab(tester, 'settings');
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Account details'), findsOneWidget);
    // A tab, not a pushed page: there is nothing to go back to.
    expect(find.byIcon(Icons.chevron_left), findsNothing);
  });

  testWidgets('back on another home tab returns to playlists', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: _testHomePage()));
    await tester.pumpAndSettle();
    await _openHomeTab(tester, 'blends');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('My playlists'), findsOneWidget);
    expect(find.byType(NowPlayingCard), findsOneWidget);
  });

  testWidgets('every home tab fits with large system text', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData.fromView(tester.view)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: _testHomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final tab in ['blends', 'settings']) {
      await _openHomeTab(tester, tab);
      expect(tester.takeException(), isNull, reason: '$tab tab');
    }
  });

  testWidgets('home tab labels fit with large system text', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Narrow: labels are too wide. Wide: they fit across but are too tall
    // for the bar, so they must shrink in height too.
    for (final width in [320.0, 1400.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData.fromView(tester.view)
                .copyWith(textScaler: const TextScaler.linear(3)),
            child: Scaffold(
              bottomNavigationBar: HomeTabBar(
                tabs: const [
                  HomeTab(
                    key: ValueKey('a'),
                    label: 'Playlists',
                    icon: Icons.queue_music_outlined,
                    selectedIcon: Icons.queue_music,
                  ),
                  HomeTab(
                    key: ValueKey('b'),
                    label: 'Blends',
                    icon: Icons.join_inner,
                    selectedIcon: Icons.join_full,
                  ),
                  HomeTab(
                    key: ValueKey('c'),
                    label: 'Settings',
                    icon: Icons.settings_outlined,
                    selectedIcon: Icons.settings,
                  ),
                ],
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'width $width');
    }
  });

  testWidgets('screen readers can switch home tabs', (
    WidgetTester tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(home: _testHomePage()));
    await tester.pumpAndSettle();

    tester.semantics.tap(find.semantics.byLabel('Blends').first);
    await tester.pumpAndSettle();

    expect(find.text('Days you plan with friends'), findsOneWidget);
    semantics.dispose();
  });

  test('blends are archived only after all selected dates pass', () {
    final today = DateTime(2026, 12, 5);
    BlendConnection withDates(List<DateTime> dates) => BlendConnection(
      blendId: 'blend-id',
      user1Id: 'current-user',
      user2Id: 'friend-user',
      otherUserId: 'friend-user',
      otherUsername: 'Edward',
      status: 'accepted',
      isIncoming: false,
      selectedDates: dates,
    );

    expect(
      blendDatesHavePassed(
        withDates([DateTime(2026, 12, 1), DateTime(2026, 12, 4)]),
        today: today,
      ),
      isTrue,
    );
    expect(
      blendDatesHavePassed(
        withDates([DateTime(2026, 12, 4), DateTime(2026, 12, 6)]),
        today: today,
      ),
      isFalse,
    );
    expect(blendDatesHavePassed(withDates([]), today: today), isFalse);
  });

  test('event data captures the icon codepoint', () {
    final event = EventData.fromMap({
      'id': 'event-id',
      'user_id': 'user-id',
      'event_name': 'Study',
      'icon_codepoint': 0xe8b6,
      'start_time': '2026-11-25T09:00:00.000',
      'end_time': '2026-11-25T10:00:00.000',
      'created_at': '2026-11-24T12:00:00.000',
    });

    expect(event.iconCodepoint, 0xe8b6);
  });

  testWidgets('shows the frontend home sections', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: _testHomePage()));
    await tester.pumpAndSettle();

    expect(find.text('My playlists'), findsOneWidget);
    final homeScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(homeScaffold.bottomNavigationBar, isA<HomeTabBar>());
    // Blends live on their own tab now, not under the playlists.
    expect(
      find.descendant(
        of: find.byType(ListView).first,
        matching: find.text('Blends'),
      ),
      findsNothing,
    );
    for (final label in ['Playlists', 'Blends', 'Settings']) {
      expect(
        find.descendant(
          of: find.byType(HomeTabBar),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('blend card grows with large system text instead of clipping', (
    WidgetTester tester,
  ) async {
    const connection = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'current-user',
      user2Id: 'friend-user',
      otherUserId: 'friend-user',
      otherUsername: 'Edward',
      status: 'accepted',
      isIncoming: false,
      myPreviewEvent: 'Travel to school',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: ListView(
              children: [
                AcceptedBlendCard(connection: connection, onTap: () {}),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('You + Edward'), findsOneWidget);
    expect(find.text('Nothing scheduled'), findsOneWidget);
  });

  testWidgets('pulling down on the home page reloads blends', (
    WidgetTester tester,
  ) async {
    var loads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(
          blendLoader: () async {
            loads++;
            return const BlendHomeData();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(loads, 1);

    await tester.fling(
      find.text('No playlists yet. Tap + to create one.'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(loads, 2);

    await _openHomeTab(tester, 'blends');
    await tester.fling(
      find.text('No active blends. Tap + to start one with a friend.'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(loads, 3);
  });

  testWidgets('shows accepted blends and their event previews', (
    WidgetTester tester,
  ) async {
    const connection = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'current-user',
      user2Id: 'friend-user',
      otherUserId: 'friend-user',
      otherUsername: 'Edward',
      status: 'accepted',
      isIncoming: false,
      myPreviewEvent: 'Travel to school',
      otherPreviewEvent: 'Study physics',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(
          blendLoader: () async => const BlendHomeData(accepted: [connection]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openHomeTab(tester, 'blends');

    expect(find.text('Edward'), findsOneWidget);
    expect(find.text('Travel to school'), findsOneWidget);
    expect(find.text('Study physics'), findsOneWidget);
  });

  testWidgets('shows a helpful message when there are no active blends', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(blendLoader: () async => const BlendHomeData()),
      ),
    );
    await tester.pumpAndSettle();
    await _openHomeTab(tester, 'blends');

    expect(
      find.text('No active blends. Tap + to start one with a friend.'),
      findsOneWidget,
    );
  });

  testWidgets('hides past playlists from the home screen', (
    WidgetTester tester,
  ) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final playlistDate = DateTime(
      yesterday.year,
      yesterday.month,
      yesterday.day,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(
          playlistLoader: () async => [
            {
              'id': 'past-playlist',
              'date': playlistDate.toIso8601String(),
              'playlist_name': 'Yesterday',
            },
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No playlists yet. Tap + to create one.'), findsOneWidget);
    expect(find.text('Yesterday'), findsNothing);
  });

  testWidgets('hides blends with only past dates from the home screen', (
    WidgetTester tester,
  ) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final pastBlend = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'current-user',
      user2Id: 'friend-user',
      otherUserId: 'friend-user',
      otherUsername: 'Edward',
      status: 'accepted',
      isIncoming: false,
      selectedDates: [DateTime(yesterday.year, yesterday.month, yesterday.day)],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(
          blendLoader: () async => BlendHomeData(accepted: [pastBlend]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openHomeTab(tester, 'blends');

    expect(
      find.text('No active blends. Tap + to start one with a friend.'),
      findsOneWidget,
    );
    expect(find.text('You + Edward'), findsNothing);
  });

  testWidgets('each home tab has its own add action', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: _testHomePage()));
    await tester.pumpAndSettle();

    expect(find.byTooltip('New playlist'), findsOneWidget);
    expect(find.byTooltip('New blend'), findsNothing);
    await tester.tap(find.byTooltip('New playlist'));
    await tester.pumpAndSettle();
    expect(find.text('Create new playlist'), findsOneWidget);
    Navigator.of(tester.element(find.text('Create new playlist'))).pop();
    await tester.pumpAndSettle();

    await _openHomeTab(tester, 'blends');
    expect(find.byTooltip('New blend'), findsOneWidget);
    expect(find.byTooltip('Pending blends'), findsOneWidget);
    expect(find.byTooltip('New playlist'), findsNothing);
  });

  testWidgets('pending blends button shows how many invitations wait', (
    WidgetTester tester,
  ) async {
    final invitation = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'inviter-id',
      user2Id: 'current-user',
      otherUserId: 'inviter-id',
      otherUsername: 'Edward',
      status: 'pending',
      isIncoming: true,
      selectedDates: [DateTime(2026, 11, 25)],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(
          blendLoader: () async => BlendHomeData(incoming: [invitation]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openHomeTab(tester, 'blends');

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('pending-blends-action')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('pending blend action opens the invitations page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: _testHomePage()));
    await tester.pumpAndSettle();

    await _openHomeTab(tester, 'blends');
    await tester.tap(find.byTooltip('Pending blends'));
    await tester.pumpAndSettle();

    expect(find.byType(PendingBlendsPage), findsOneWidget);
    expect(find.text('No pending invitations'), findsOneWidget);
  });

  testWidgets('incoming invitations can be accepted from the pending page', (
    WidgetTester tester,
  ) async {
    var responded = false;
    final invitation = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'inviter-id',
      user2Id: 'current-user',
      otherUserId: 'inviter-id',
      otherUsername: 'Edward',
      status: 'pending',
      isIncoming: true,
      selectedDates: [DateTime(2026, 11, 25)],
      description: 'Study together',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PendingBlendsPage(
          blendLoader: () async => responded
              ? const BlendHomeData()
              : BlendHomeData(incoming: [invitation]),
          responder: (invitation, {required accept}) async {
            responded = accept;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edward'), findsOneWidget);
    expect(find.text('25 Nov'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(responded, isTrue);
    expect(find.text('No pending invitations'), findsOneWidget);
  });

  testWidgets('outgoing invitations can be deleted from the pending page', (
    WidgetTester tester,
  ) async {
    var deleted = false;
    final invitation = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'current-user',
      user2Id: 'invitee-id',
      otherUserId: 'invitee-id',
      otherUsername: 'Edward',
      status: 'pending',
      isIncoming: false,
      selectedDates: [DateTime(2026, 11, 25)],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PendingBlendsPage(
          blendLoader: () async => deleted
              ? const BlendHomeData()
              : BlendHomeData(outgoing: [invitation]),
          invitationDeleter: (_) async {
            deleted = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edward'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete invitation'));
    await tester.pumpAndSettle();

    expect(deleted, isTrue);
    expect(find.text('No pending invitations'), findsOneWidget);
  });

  testWidgets('incoming invitations can be deleted from the pending page', (
    WidgetTester tester,
  ) async {
    var deleted = false;
    final invitation = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'inviter-id',
      user2Id: 'current-user',
      otherUserId: 'inviter-id',
      otherUsername: 'Edward',
      status: 'pending',
      isIncoming: true,
      selectedDates: [DateTime(2026, 11, 25)],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PendingBlendsPage(
          blendLoader: () async => deleted
              ? const BlendHomeData()
              : BlendHomeData(incoming: [invitation]),
          invitationDeleter: (_) async {
            deleted = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edward'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete invitation'));
    await tester.pumpAndSettle();

    expect(deleted, isTrue);
    expect(find.text('No pending invitations'), findsOneWidget);
  });

  testWidgets('profile avatar falls back from icon to initial', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            const ProfileAvatar(username: 'edward'),
            ProfileAvatar(
              username: 'edward',
              avatar: AvatarInfo(
                iconCodepoint: Icons.pets.codePoint,
                colorValue: 0xFF475FAB,
              ),
            ),
            // Unknown codepoints (e.g. icon removed from the list) use the initial.
            const ProfileAvatar(
              username: 'zoe',
              avatar: AvatarInfo(iconCodepoint: 1),
            ),
          ],
        ),
      ),
    );

    expect(find.text('E'), findsOneWidget);
    expect(find.byIcon(Icons.pets), findsOneWidget);
    expect(find.text('Z'), findsOneWidget);
  });

  testWidgets('profile page opens the profile icon editor', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProfilePage(
          profileLoader: () async =>
              const Profile(userId: 'test-user', username: 'testname'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('T'), findsOneWidget);
    await tester.tap(find.text('T'));
    await tester.pumpAndSettle();

    expect(find.text('Profile icon'), findsOneWidget);
    expect(find.text('Upload photo'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.rocket_launch));
    await tester.pumpAndSettle();
    // Preview updates to the picked icon (grid tile + preview).
    expect(find.byIcon(Icons.rocket_launch), findsNWidgets(2));
  });

  testWidgets('blend username field suggests similar usernames', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CreateBlendDialog(
            usernameSearch: (query) async => [
              (username: 'john', avatar: const AvatarInfo()),
              (username: 'johnny', avatar: const AvatarInfo()),
            ],
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'jonh');
    await tester.pumpAndSettle();

    expect(find.text('johnny'), findsOneWidget);
    await tester.tap(find.text('john'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'john',
    );
    expect(find.text('johnny'), findsNothing);
  });

  testWidgets('creates a username blend invitation with dates and a note', (
    WidgetTester tester,
  ) async {
    String? createdUsername;
    List<DateTime>? createdDates;
    String? createdDescription;

    await tester.pumpWidget(
      MaterialApp(
        home: _testHomePage(
          blendCreator: (username, dates, description) async {
            createdUsername = username;
            createdDates = dates;
            createdDescription = description;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openHomeTab(tester, 'blends');
    await tester.tap(find.byTooltip('New blend'));
    await tester.pumpAndSettle();

    expect(find.text('Create new blend'), findsOneWidget);
    final bottomSheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    expect(
      bottomSheet.shape,
      const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    );
    expect(
      tester.widget<Text>(find.text('Create new blend')).style?.fontSize,
      AppFontSize.subheadline,
    );
    expect(find.text('Username'), findsOneWidget);
    await tester.ensureVisible(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    final usernameError = tester.widget<Text>(find.text('Enter a username.'));
    expect(usernameError.style?.color, const Color(0xFFB3261E));
    expect(usernameError.style?.fontSize, AppFontSize.body);

    await tester.ensureVisible(find.text('Choose dates'));
    await tester.tap(find.text('Choose dates'));
    await tester.pumpAndSettle();
    // Pick two days at once; the first in-range day may be near month end,
    // so step forward a month to be sure both exist.
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10'));
    await tester.tap(find.text('12'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 7 days selected'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'edward');
    await tester.enterText(find.byType(TextField).last, 'Study together');
    await tester.ensureVisible(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(createdUsername, 'edward');
    expect(createdDates, hasLength(2));
    expect(createdDescription, 'Study together');
  });

  testWidgets('shows a message after email confirmation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: EmailConfirmedPage(onLogIn: () {})),
    );

    expect(
      find.text('Your email has been confirmed. Log in to continue.'),
      findsOneWidget,
    );
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('settings account button opens the profile page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    expect(find.byType(LiquidGlassLens), findsNothing);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Account details'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Appearance')).style?.fontSize,
      tester.widget<Text>(find.text('Account')).style?.fontSize,
    );
    final appearanceFontSize = tester
        .widget<Text>(find.text('Appearance'))
        .style!
        .fontSize!;
    final darkModeFontSize = tester
        .widget<Text>(find.text('Dark mode'))
        .style!
        .fontSize!;
    final descriptionFontSize = tester
        .widget<Text>(find.text('Use a darker appearance throughout Daylist'))
        .style!
        .fontSize!;
    expect(darkModeFontSize, greaterThan(descriptionFontSize));
    expect(darkModeFontSize, lessThan(appearanceFontSize));
    await tester.tap(find.text('Account details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(ProfilePage), findsOneWidget);
  });

  testWidgets('settings Archive opens the Blends and Playlists choices', (
    WidgetTester tester,
  ) async {
    final archiveService = _TestArchiveService();
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          profileLoader: () async => null,
          archiveService: archiveService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Archive'));
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();

    expect(find.text('Blends'), findsOneWidget);
    expect(find.text('Playlists'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('archive-blends')));
    await tester.pumpAndSettle();
    expect(find.text('No archived blends.'), findsOneWidget);
  });

  testWidgets('archived playlists can be permanently deleted', (
    WidgetTester tester,
  ) async {
    final archiveService = _TestArchiveService(
      playlists: [
        {
          'id': 'past-playlist',
          'date': '2026-12-01',
          'playlist_name': 'Yesterday',
        },
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ArchivedPlaylistsPage(archiveService: archiveService)),
    );
    await tester.pumpAndSettle();

    // Past playlists: swipe left to delete, confirm, then the Undo window.
    await tester.drag(find.text('Yesterday'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Playlist deleted'), findsOneWidget);
    expect(find.text('No archived playlists.'), findsOneWidget);
    expect(archiveService.deletedPlaylistId, isNull);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(archiveService.deletedPlaylistId, 'past-playlist');
  });

  testWidgets('undoing an archived playlist deletion keeps it', (
    WidgetTester tester,
  ) async {
    final archiveService = _TestArchiveService(
      playlists: [
        {
          'id': 'past-playlist',
          'date': '2026-12-01',
          'playlist_name': 'Yesterday',
        },
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: ArchivedPlaylistsPage(archiveService: archiveService)),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('Yesterday'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(find.text('Yesterday'), findsOneWidget);
    expect(archiveService.deletedPlaylistId, isNull);
  });

  testWidgets('archived blends can be deleted from only this account', (
    WidgetTester tester,
  ) async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final blend = BlendConnection(
      blendId: 'blend-id',
      user1Id: 'current-user',
      user2Id: 'friend-user',
      otherUserId: 'friend-user',
      otherUsername: 'Edward',
      status: 'accepted',
      isIncoming: false,
      selectedDates: [DateTime(yesterday.year, yesterday.month, yesterday.day)],
    );
    final archiveService = _TestArchiveService(blends: [blend]);
    await tester.pumpWidget(
      MaterialApp(home: ArchivedBlendsPage(archiveService: archiveService)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete Blend permanently'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('other person will still have access'),
      findsOneWidget,
    );
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();

    expect(archiveService.deletedBlend, same(blend));
    expect(find.text('No archived blends.'), findsOneWidget);
  });

  testWidgets('profile account details contains the sign out action', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProfilePage(
          profileLoader: () async =>
              const Profile(userId: 'test-user', username: 'testname'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('dark mode updates the app theme and persists its setting', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    isDarkModeEnabled.value = false;
    await tester.pumpWidget(const MyApp(home: SettingsPage()));

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      false,
    );
    expect(
      Theme.of(tester.element(find.text('Dark mode'))).brightness,
      Brightness.light,
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(isDarkModeEnabled.value, isTrue);
    expect(preferences.getBool('dark_mode_enabled'), isTrue);
    expect(
      Theme.of(tester.element(find.text('Dark mode'))).brightness,
      Brightness.dark,
    );

    isDarkModeEnabled.value = false;
    await loadAppThemePreference();
    expect(isDarkModeEnabled.value, isTrue);

    await setDarkModeEnabled(false);
    await tester.pumpAndSettle();
  });

  testWidgets('canceling a username edit returns to the summary', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'dark_mode_enabled': true});
    await loadAppThemePreference();
    await tester.pumpWidget(
      MyApp(
        home: SettingsPage(
          profileLoader: () async =>
              const Profile(userId: 'test-user', username: 'testname'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Account details'));
    await tester.pumpAndSettle();
    expect(find.text('User ID'), findsNothing);
    await tester.tap(find.text('Username'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Account details'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('testname'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await setDarkModeEnabled(false);
  });
}
