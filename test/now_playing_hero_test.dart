import 'package:daylist/components/now_playing_card.dart';
import 'package:daylist/screens/now_playing_view.dart';
import 'package:daylist/transitions/slide_up.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('NowPlayingCard hero transitions into NowPlayingView', (
    WidgetTester tester,
  ) async {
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

  testWidgets('edit fields slide down and completion action hides', (
    WidgetTester tester,
  ) async {
    const eventId = 'study';
    final events = [
      {
        'id': eventId,
        'event_name': 'Study',
        'description': 'Read chapter',
        'location': 'Library',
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
          isEditing: false,
        ),
      ),
    );

    expect(find.byKey(const ValueKey('mark-as-done-button')), findsOneWidget);
    await tester.tap(find.byTooltip('Edit event details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    for (final key in [
      'event-title-field',
      'event-date-field',
      'event-start-time-field',
      'event-end-time-field',
      'event-location-field',
      'event-notes-field',
    ]) {
      final field = find.byKey(ValueKey(key));
      expect(field, findsOneWidget);
      final slide = find.ancestor(
        of: field,
        matching: find.byType(SlideTransition),
      );
      expect(slide, findsWidgets);
      final transition = tester.widget<SlideTransition>(slide.first);
      expect(transition.position.value.dy, lessThan(0), reason: key);
    }

    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mark-as-done-button')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
