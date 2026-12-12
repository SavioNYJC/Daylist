import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/screens/home_page.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'home now playing card flies to the same position in its playlist',
    (WidgetTester tester) async {
      // Home's empty bottom bar reserves this inset; Playlist must reserve
      // the same space or the card lands lower on devices with a home bar.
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
      expect(tester.getRect(playlistHero), homeCardRect);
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
    },
  );
}
