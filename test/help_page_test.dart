import 'package:daylist/screens/help_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('help search filters answered questions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HelpPage(
          sections: [
            (
              'Basics',
              [
                ('How do I add an event?', 'Tap New in a playlist.'),
                ('What is a Blend?', 'A shared day with a friend.'),
                ('Unanswered question', ''),
              ],
            ),
          ],
        ),
      ),
    );

    expect(find.text('How do I add an event?'), findsOneWidget);
    expect(find.text('Unanswered question'), findsNothing);

    // Matches the answer text, not just the question.
    await tester.enterText(find.byType(TextField), 'friend');
    await tester.pump();
    expect(find.text('What is a Blend?'), findsOneWidget);
    expect(find.text('How do I add an event?'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No answers match "zzz".'), findsOneWidget);
    // Contact us lives on the Settings page now, not under the answers.
    expect(find.text('Contact us'), findsNothing);
  });
}
