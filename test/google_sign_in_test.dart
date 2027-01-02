import 'package:daylist/components/google_sign_in_button.dart';
import 'package:daylist/screens/choose_username_page.dart';
import 'package:daylist/screens/login_page.dart';
import 'package:daylist/screens/welcome_page.dart';
import 'package:daylist/utils/auth_redirect.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Widget _gate({
  String? signUpUsername,
  Future<String?> Function()? load,
  Future<String?> Function(String)? save,
  Future<void> Function()? onLogOut,
}) => MaterialApp(
  home: UsernameGate(
    signUpUsername: signUpUsername,
    load: load ?? () async => null,
    save: save ?? (_) async => null,
    onLogOut: onLogOut ?? () async {},
    child: const Text('home'),
  ),
);

void main() {
  testWidgets('welcome and login pages offer Google on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final page in const [WelcomePage(), LoginPage()]) {
      await tester.pumpWidget(MaterialApp(home: page));
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('says so when the browser does not open', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: GoogleSignInButton(signIn: () async => false)),
    );
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not open Google sign-in. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('email sign-ups go straight home without a lookup', (
    tester,
  ) async {
    await tester.pumpWidget(
      _gate(signUpUsername: 'sam', load: () => fail('looked up the username')),
    );
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a user with a saved username goes home', (tester) async {
    await tester.pumpWidget(_gate(load: () async => 'sam'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a failed lookup does not lock the user out', (tester) async {
    await tester.pumpWidget(
      _gate(load: () async => throw Exception('offline')),
    );
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a new Google user picks a free username first', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(
      _gate(
        save: (username) async {
          saved.add(username);
          return username == 'taken' ? 'That username is taken.' : null;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('home'), findsNothing);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a username.'), findsOneWidget);
    expect(saved, isEmpty);

    await tester.enterText(find.byType(TextField), 'taken');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('That username is taken.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' sam ');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(saved, ['taken', 'sam']);
    expect(find.text('home'), findsOneWidget);
  });

  test('backing out of Google is not an expired email link', () {
    expect(
      isCancelledSignIn(const AuthException('denied', code: 'access_denied')),
      isTrue,
    );
    expect(
      isCancelledSignIn(
        const AuthException(
          'expired',
          code: 'access_denied',
          statusCode: 'otp_expired',
        ),
      ),
      isFalse,
    );
  });
}
