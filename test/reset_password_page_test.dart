import 'package:daylist/screens/reset_password_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Back to login calls the supplied callback', (
    WidgetTester tester,
  ) async {
    var returnedToLogin = false;
    await tester.pumpWidget(
      MaterialApp(
        home: ResetPasswordPage(
          onBackToLogin: () {
            returnedToLogin = true;
          },
        ),
      ),
    );

    await tester.tap(find.text('Back to login'));

    expect(returnedToLogin, isTrue);
  });
}
