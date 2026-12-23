import 'package:daylist/components/app_button.dart';
import 'package:daylist/components/glass.dart';
import 'package:daylist/utils/themes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final theme in [appTheme, darkAppTheme]) {
    testWidgets('glass buttons use readable text (${theme.brightness.name})', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: GlassButton(onPressed: () {}, child: const Text('Tap')),
        ),
      );
      final style = DefaultTextStyle.of(tester.element(find.text('Tap'))).style;
      expect(style.color, theme.colorScheme.onSurface);
    });
  }

  testWidgets('a busy button shows a spinner and ignores taps', (tester) async {
    var taps = 0;
    Widget button({required bool busy}) => MaterialApp(
      home: AppButton(label: 'Create', busy: busy, onPressed: () => taps++),
    );
    await tester.pumpWidget(button(busy: false));
    await tester.tap(find.byType(AppButton));
    expect(taps, 1);

    await tester.pumpWidget(button(busy: true));
    await tester.tap(find.byType(AppButton));
    expect(taps, 1);
    expect(find.text('Create'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
