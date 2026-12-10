import 'package:daylist/components/event_completion_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('tapping toggles and swaps the icon for a check', (
    tester,
  ) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: EventCompletionIcon(
              icon: Icons.school,
              isCompleted: completed,
              onTap: () => setState(() => completed = !completed),
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.school), findsOneWidget);

    await tester.tap(find.byType(EventCompletionIcon));
    await tester.pumpAndSettle();

    expect(completed, isTrue);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.byIcon(Icons.school), findsNothing);
  });

  testWidgets('without onTap the icon is not tappable', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: EventCompletionIcon(icon: Icons.school, isCompleted: false),
        ),
      ),
    );
    await tester.tap(find.byType(EventCompletionIcon));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.school), findsOneWidget);
  });
}
