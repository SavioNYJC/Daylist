import 'package:daylist/components/floating_list_item.dart';
import 'package:daylist/components/playlist_event_tile.dart';
import 'package:daylist/screens/now_playing_view.dart';
import 'package:daylist/transitions/slide_up.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('long-press menu left-aligns a fallback for missing notes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaylistEventTile(
            event: {
              'id': 'study',
              'event_name': 'Study',
              'description': '  ',
              'icon_codepoint': Icons.event.codePoint,
              'start_time': '2026-12-06T09:00:00Z',
              'end_time': '2026-12-06T10:00:00Z',
            },
            index: 0,
            floatingItemKey: GlobalKey<FloatingListItemState>(),
            isEditingOrder: false,
            isCompleted: false,
            isOverdue: false,
            onToggleCompletion: () {},
            onOpen: ({
              required isEditing,
              required nameHeroTag,
              required iconHeroTag,
            }) {},
            onDelete: () {},
            onFloatingChanged: (_) {},
          ),
        ),
      ),
    );

    await tester.longPress(find.text('Study'));
    await tester.pumpAndSettle();

    final notes = find.text('No notes for this event');
    expect(notes, findsOneWidget);
    expect(tester.widget<Text>(notes).textAlign, TextAlign.left);
    expect(
      tester.getCenter(notes).dx,
      closeTo(
        tester.getCenter(find.byKey(const ValueKey('event-notes-divider'))).dx,
        5,
      ),
    );
  });

  testWidgets(
    'edit fades the floating card while its Hero flies to the route',
    (WidgetTester tester) async {
      const heroTag = 'floating-event-card';
      const eventNameHeroTag = 'floating-event-name';
      final floatingItemKey = GlobalKey<FloatingListItemState>();
      final floatingChanges = <bool>[];
      var surfaceFlightStarted = false;
      var eventNameFlightStarted = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FloatingListItem(
                  key: floatingItemKey,
                  onFloatingChanged: floatingChanges.add,
                  floatingChild: SizedBox(
                    width: 180,
                    height: 80,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Hero(
                            tag: heroTag,
                            child: const SizedBox.expand(),
                          ),
                        ),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Hero(
                            tag: eventNameHeroTag,
                            child: Text('Study'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  bottomMenu: IconButton(
                    key: const ValueKey('edit-event'),
                    onPressed: () {
                      floatingItemKey.currentState!.fadeOut();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            body: Center(
                              child: Stack(
                                children: [
                                  Hero(
                                    tag: heroTag,
                                    flightShuttleBuilder:
                                        (
                                          context,
                                          animation,
                                          direction,
                                          fromHeroContext,
                                          toHeroContext,
                                        ) {
                                          surfaceFlightStarted = true;
                                          return const SizedBox.expand();
                                        },
                                    child: const SizedBox(
                                      width: 280,
                                      height: 140,
                                    ),
                                  ),
                                  Hero(
                                    tag: eventNameHeroTag,
                                    flightShuttleBuilder:
                                        (
                                          context,
                                          animation,
                                          direction,
                                          fromHeroContext,
                                          toHeroContext,
                                        ) {
                                          eventNameFlightStarted = true;
                                          return const Text('Study');
                                        },
                                    child: const Text('Study'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.edit),
                  ),
                  child: const Text('event'),
                ),
              ),
            ),
          ),
        ),
      );

      final longPress = await tester.startGesture(
        tester.getCenter(find.text('event')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 100));
      final childOpacityAnimation = tester.widget<FadeTransition>(
        find.descendant(
          of: find.descendant(
            of: find.byType(FloatingListItem),
            matching: find.byType(AnimatedOpacity),
          ),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(childOpacityAnimation.opacity.value, inExclusiveRange(0, 1));
      await longPress.up();
      await tester.pumpAndSettle();
      expect(floatingChanges, [true]);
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

      await tester.tap(find.byKey(const ValueKey('edit-event')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(surfaceFlightStarted, isTrue);
      expect(eventNameFlightStarted, isTrue);
      final fade = tester.widget<FadeTransition>(
        find.byKey(const ValueKey('floating-list-item-overlay-fade')),
      );
      expect(fade.opacity.value, inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(floatingChanges, [true, false]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('editing NowPlayingView opens from the floating menu cleanly', (
    WidgetTester tester,
  ) async {
    const surfaceHeroTag = 'floating-study-surface';
    const eventNameHeroTag = 'floating-study-name';
    const eventId = 'study';
    final events = [
      {
        'id': eventId,
        'event_name': 'Study',
        'description': 'Read chapter',
        'location': 'Library',
        'icon_codePoint': Icons.event.codePoint,
      },
    ];
    final floatingItemKey = GlobalKey<FloatingListItemState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FloatingListItem(
                key: floatingItemKey,
                floatingChild: SizedBox(
                  width: 220,
                  height: 100,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Hero(
                          tag: surfaceHeroTag,
                          child: const SizedBox.expand(),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Hero(
                          tag: eventNameHeroTag,
                          child: const Text('Study'),
                        ),
                      ),
                    ],
                  ),
                ),
                bottomMenu: IconButton(
                  key: const ValueKey('edit-study-event'),
                  onPressed: () {
                    floatingItemKey.currentState!.fadeOut();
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
                          isEditing: true,
                          eventNameHeroTag: eventNameHeroTag,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit),
                ),
                child: const Text('event'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.longPress(find.text('event'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-study-event')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('event-title-field')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('floating list overlay updates when parent state changes', (
    WidgetTester tester,
  ) async {
    late StateSetter updateParent;
    var completed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                updateParent = setState;
                return FloatingListItem(
                  floatingChild: const SizedBox(width: 80, height: 40),
                  bottomMenu: Icon(
                    completed ? Icons.refresh : Icons.check_outlined,
                  ),
                  onFloatingChanged: (_) {},
                  child: const Text('event'),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.longPress(find.text('event'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_outlined), findsOneWidget);

    updateParent(() {
      completed = true;
    });
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });
}
