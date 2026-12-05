import 'package:daylist/components/floating_list_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
