import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/screens/home_page.dart';
import 'package:daylist/screens/playlist.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('home now playing card flies into its playlist and back', (
    WidgetTester tester,
  ) async {
    // Both pages keep their cards clear of the system home bar inset.
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    const playlistId = 'today-playlist';
    final startTime = DateTime.now().subtract(const Duration(minutes: 10));
    final endTime = startTime.add(const Duration(hours: 1));
    final playlists = [
      {
        'id': playlistId,
        'date': DateTime.now().toIso8601String(),
        'playlist_name': 'Today playlist',
        'time_range': <String, DateTime?>{},
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          blendLoader: () async => const BlendHomeData(),
          playlistLoader: () async => playlists,
          activeEventLoader: () async => HomeActiveEvent(
            name: 'Study',
            playlistId: playlistId,
            eventId: 'study-event',
            iconCodepoint: Icons.event.codePoint,
            startTime: startTime,
            endTime: endTime,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final homeCardRect = tester.getRect(find.byType(NowPlayingCard));
    tester.widget<ListTile>(find.byType(ListTile).first).onTap!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final surfaceHeroes = find.byWidgetPredicate(
      (widget) =>
          widget is Hero &&
          widget.tag == 'now-playing-card-surface-$playlistId',
      skipOffstage: false,
    );
    expect(surfaceHeroes, findsNWidgets(2));
    await tester.pumpAndSettle();

    final playlistHero = find.byWidgetPredicate(
      (widget) =>
          widget is Hero &&
          widget.tag == 'now-playing-card-surface-$playlistId',
    );
    expect(playlistHero, findsOneWidget);
    expect(tester.widget<Hero>(playlistHero).child, isA<Material>());
    // Home's card sits above the tab bar, so it only drops straight down.
    final playlistCardRect = tester.getRect(playlistHero);
    expect(playlistCardRect.size, homeCardRect.size);
    expect(playlistCardRect.left, homeCardRect.left);
    expect(playlistCardRect.top, greaterThan(homeCardRect.top));
    expect(tester.takeException(), isNull);

    // The destination Hero must remain enabled after the playlist finishes
    // loading so the same card can fly back when the route is popped.
    Navigator.of(tester.element(find.byType(NowPlayingCard))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(surfaceHeroes, findsNWidgets(2));
    await tester.pumpAndSettle();

    expect(find.byType(NowPlayingCard), findsOneWidget);
    expect(tester.getRect(find.byType(NowPlayingCard)), homeCardRect);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'playlist card keeps the active event and full-card Hero across days',
    (WidgetTester tester) async {
      const todayPlaylistId = 'today-playlist';
      const otherPlaylistId = 'other-playlist';
      final now = DateTime.now();
      final playlists = [
        {
          'id': todayPlaylistId,
          'date': now.toIso8601String(),
          'playlist_name': 'Today playlist',
          'time_range': <String, DateTime?>{},
        },
        {
          'id': otherPlaylistId,
          'date': now.add(const Duration(days: 1)).toIso8601String(),
          'playlist_name': 'Other playlist',
          'time_range': <String, DateTime?>{},
        },
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            blendLoader: () async => const BlendHomeData(),
            playlistLoader: () async => playlists,
            activeEventLoader: () async => HomeActiveEvent(
              name: 'Current active event',
              playlistId: todayPlaylistId,
              startTime: now.subtract(const Duration(minutes: 10)),
              endTime: now.add(const Duration(minutes: 10)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final homeCardRect = tester.getRect(find.byType(NowPlayingCard));
      final otherPlaylistTile = tester.widget<ListTile>(
        find.ancestor(
          of: find.text('Other playlist'),
          matching: find.byType(ListTile),
        ),
      );
      final surfaceHeroes = find.byWidgetPredicate(
        (widget) =>
            widget is Hero &&
            widget.tag == 'now-playing-card-surface-$todayPlaylistId',
      );
      otherPlaylistTile.onTap!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(surfaceHeroes, findsNWidgets(2));
      await tester.pumpAndSettle();

      expect(find.byType(Playlist), findsOneWidget);
      expect(surfaceHeroes, findsOneWidget);
      final destinationHero = tester.widget<Hero>(surfaceHeroes);
      expect(destinationHero.child, isA<Material>());
      final playlistCard = find.descendant(
        of: find.byType(Playlist),
        matching: find.byType(NowPlayingCard),
      );
      expect(
        tester.widget<NowPlayingCard>(playlistCard).eventName,
        'Current active event',
      );
      expect(tester.getRect(playlistCard).size, homeCardRect.size);

      Navigator.of(tester.element(find.byType(Playlist))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(surfaceHeroes, findsNWidgets(2));
      await tester.pumpAndSettle();

      expect(find.byType(Playlist), findsNothing);
      expect(find.byType(NowPlayingCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
