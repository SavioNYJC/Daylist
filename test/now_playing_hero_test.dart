import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/screens/now_playing_view.dart';
import 'package:daylist/transitions/slide_up.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('NowPlayingCard hero transitions into NowPlayingView', (
    WidgetTester tester,
  ) async {
    const heroTag = 'now-playing-card-study';
    const eventNameHeroTag = 'now-playing-card-event-name-study';
    const eventId = 'study';
    final events = [
      {
        'id': eventId,
        'event_name': 'Study',
        'description': 'Read chapter',
        'location': 'A very long location name that should remain constrained during the hero transition',
        'icon_codepoint': Icons.event.codePoint,
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: NowPlayingCard(
              eventName: 'Study',
              heroTag: heroTag,
              eventNameHeroTag: eventNameHeroTag,
              onTap: () {
                Navigator.of(context).push(
                  slideUpRoute(
                    NowPlayingView(
                      events: events,
                      initialEventId: eventId,
                      completedEventIds: const {},
                      onToggleCompletion: (_) async => false,
                      onSaveEventDetails: (
                        _,
                        _, {
                        required description,
                        required location,
                        required iconCodepoint,
                        required startTime,
                        required endTime,
                      }) async {},
                      startTime: DateTime(2026, 12, 6, 9),
                      endTime: DateTime(2026, 12, 6, 10),
                      isEditing: false,
                      heroTag: heroTag,
                      eventNameHeroTag: eventNameHeroTag,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Now playing'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    expect(find.text('Study'), findsOneWidget);
    expect(
      find.text(
        'A very long location name that should remain constrained during the hero transition',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == heroTag,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == eventNameHeroTag,
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing NowPlayingView exposes its event name Hero', (
    WidgetTester tester,
  ) async {
    const eventNameHeroTag = 'floating-event-name-study';
    const eventId = 'study';
    final events = [
      {
        'id': eventId,
        'event_name': 'Study',
        'description': 'Read chapter',
        'icon_codepoint': Icons.event.codePoint,
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: NowPlayingView(
          events: events,
          initialEventId: eventId,
          completedEventIds: const {},
          onToggleCompletion: (_) async => false,
          onSaveEventDetails: (
            _,
            _, {
            required description,
            required location,
            required iconCodepoint,
            required startTime,
            required endTime,
          }) async {},
          startTime: DateTime(2026, 12, 6, 9),
          endTime: DateTime(2026, 12, 6, 10),
          isEditing: true,
          eventNameHeroTag: eventNameHeroTag,
        ),
      ),
    );

    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == eventNameHeroTag,
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('event-title-field')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
