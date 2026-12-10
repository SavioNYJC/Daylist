import 'package:daylist/screens/profile_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _page(Profile profile) =>
    MaterialApp(home: ProfilePage(profileLoader: () async => profile));

void main() {
  testWidgets('shows username and email, not the user id', (tester) async {
    await tester.pumpWidget(
      _page(
        const Profile(
          userId: 'secret-id',
          username: 'testname',
          email: 'me@example.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('testname'), findsOneWidget);
    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.text('secret-id'), findsNothing);
    expect(find.text('Confirm your new email'), findsNothing);
  });

  testWidgets('tapping email opens an inline editor', (tester) async {
    await tester.pumpWidget(
      _page(const Profile(userId: 'u', email: 'me@example.com')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Email'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('a pending email change shows the verification panel', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(
        const Profile(
          userId: 'u',
          email: 'me@example.com',
          pendingEmail: 'new@example.com',
        ),
      ),
    );
    // The resend countdown ticks every second, so the page never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Confirm your new email'), findsOneWidget);
    expect(find.text("I've opened the link"), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);
    expect(find.text('Confirmation code'), findsNothing);

    await tester.tap(find.byTooltip('Keep current email'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Confirm your new email'), findsNothing);
  });
}
