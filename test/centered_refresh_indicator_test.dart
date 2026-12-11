import 'dart:async';

import 'package:daylist/components/centered_refresh_indicator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('refresh spinner settles at the viewport center', (
    WidgetTester tester,
  ) async {
    final refreshCompleter = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CenteredRefreshIndicator(
            onRefresh: () => refreshCompleter.future,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [SizedBox(height: 1000)],
            ),
          ),
        ),
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, 250));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    expect(
      tester.getCenter(find.byType(RefreshProgressIndicator)).dy,
      closeTo(tester.getCenter(find.byType(CenteredRefreshIndicator)).dy, 1),
    );

    refreshCompleter.complete();
    await tester.pumpAndSettle();
  });
}
