import 'package:daylist/components/app_tutorial.dart';
import 'package:daylist/screens/home_page.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/utils/add_content.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('playlist creation uses the supplied Supabase client', () async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );

    await expectLater(
      addPlaylistData(
        playlistName: 'Tutorial playlist',
        date: DateTime(2026, 12, 25),
        client: client,
      ),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('tutorial spotlight shows progress and animates Next', (
    WidgetTester tester,
  ) async {
    final targetKey = GlobalKey();
    final showcase = ShowcaseView.register(
      scope: 'app-tutorial-test',
      disableBarrierInteraction: true,
    );
    var advanced = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppTutorialSpotlight(
              showcaseKey: targetKey,
              scope: 'app-tutorial-test',
              step: 2,
              stepCount: appTutorialStepCount,
              title: 'Plan together',
              description: 'Compare selected days with a friend.',
              onNext: () => advanced = true,
              child: const Icon(Icons.calendar_today),
            ),
          ),
        ),
      ),
    );

    showcase.startShowCase([targetKey]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('2 of 8'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.calendar_today));
    await tester.pump();
    expect(find.text('2 of 8'), findsOneWidget);
    expect(advanced, isFalse);

    await tester.tap(find.text('Next'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(advanced, isTrue);

    showcase.dismiss();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    showcase.unregister();
  });

  testWidgets('tutorial requires creating a playlist before continuing', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );

    await tester.pumpWidget(_buildHome(client));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1 of 8'), findsOneWidget);

    await _tapAndWait(tester, 'Next');
    expect(find.text('2 of 8'), findsOneWidget);

    await _tapAndWait(tester, 'Next');
    expect(find.text('3 of 8'), findsOneWidget);

    await _tapAndWait(tester, 'Create my playlist');

    expect(find.text('Create new playlist'), findsOneWidget);
    expect(
      find.text('Create a playlist to continue your guided tour.'),
      findsOneWidget,
    );
    expect(find.text('Skip'), findsNothing);

    await _tapAndWait(tester, 'Create');
    expect(
      find.text('You must be signed in to create a playlist.'),
      findsOneWidget,
    );
    expect(find.text('Create new playlist'), findsOneWidget);

    await tester.tapAt(const Offset(2, 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Create new playlist'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('completed tutorial is not shown again for the user', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'daylist_tutorial_v2_completed_tutorial-test-user': true,
    });
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );

    await tester.pumpWidget(_buildHome(client));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('1 of 8'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _tapAndWait(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Widget _buildHome(SupabaseClient client) => MaterialApp(
  home: HomePage(
    userId: 'tutorial-test-user',
    supabaseClient: client,
    blendLoader: () async => const BlendHomeData(),
    playlistLoader: () async => <dynamic>[],
    activeEventLoader: () async => null,
  ),
);
