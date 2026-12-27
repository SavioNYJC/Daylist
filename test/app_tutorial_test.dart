import 'dart:convert';

import 'package:daylist/components/app_tutorial.dart';
import 'package:daylist/screens/home_page.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:daylist/utils/add_content.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

    final spotlight = tester.widget<Showcase>(find.byType(Showcase));
    expect(spotlight.targetBorderRadius, BorderRadius.circular(24));
    expect(spotlight.targetPadding, const EdgeInsets.all(10));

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

  testWidgets('creating the tutorial playlist opens its guided playlist tour', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final userId = 'tutorial-save-test-user';
    final createdAt = DateTime.now().toUtc().toIso8601String();
    final httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/auth/v1/user')) {
        return http.Response(
          jsonEncode({
            'id': userId,
            'aud': 'authenticated',
            'role': 'authenticated',
            'email': 'tutorial@example.com',
            'app_metadata': {
              'provider': 'email',
              'providers': ['email'],
            },
            'user_metadata': {},
            'created_at': createdAt,
          }),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }

      if (request.url.path.endsWith('/rest/v1/playlists') &&
          request.method == 'POST') {
        final requestData = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            ...requestData,
            'id': 'tutorial-save-test-playlist',
            'created_at': createdAt,
          }),
          201,
          headers: {
            'content-type': 'application/vnd.pgrst.object+json; charset=utf-8',
          },
          request: request,
        );
      }

      if (request.url.path.endsWith('/rest/v1/playlists') &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({'date': DateTime.now().toIso8601String()}),
          200,
          headers: {
            'content-type': 'application/vnd.pgrst.object+json; charset=utf-8',
          },
          request: request,
        );
      }

      if (request.url.path.endsWith('/rest/v1/events')) {
        return http.Response('[]', 200, request: request);
      }

      fail('Unexpected Supabase request: ${request.method} ${request.url}');
    });

    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'test-key',
      httpClient: httpClient,
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        persistSession: false,
      ),
    );
    final client = Supabase.instance.client;
    final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final jwtHeader = base64Url
        .encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'))
        .replaceAll('=', '');
    final jwtPayload = base64Url
        .encode(
          utf8.encode(
            jsonEncode({
              'sub': userId,
              'aud': 'authenticated',
              'role': 'authenticated',
              'iat': nowSeconds,
              'exp': nowSeconds + 3600,
            }),
          ),
        )
        .replaceAll('=', '');
    await client.auth.setSession(
      'tutorial-test-refresh-token',
      accessToken: '$jwtHeader.$jwtPayload.c2lnbmF0dXJl',
    );

    await tester.pumpWidget(_buildHome(client, userId: userId));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _tapAndWait(tester, 'Next');
    await _tapAndWait(tester, 'Next');
    await _tapAndWait(tester, 'Create my playlist');

    await tester.enterText(find.byType(TextField).first, 'Tutorial day');
    await tester.tap(find.byType(TextField).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await _tapAndWait(tester, 'Create');

    expect(find.text('Create new playlist'), findsNothing);
    expect(tester.takeException(), isNull);
    expect(find.text('4 of 8'), findsOneWidget);

    await _tapAndWait(tester, 'Add event');
    expect(find.text('Create new event'), findsOneWidget);
    Navigator.of(tester.element(find.text('Create new event'))).pop();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(tester.takeException(), isNull);
    expect(find.text('4 of 8'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _tapAndWait(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Widget _buildHome(
  SupabaseClient client, {
  String userId = 'tutorial-test-user',
}) => MaterialApp(
  navigatorObservers: [RouteTransitionObserver()],
  home: HomePage(
    userId: userId,
    supabaseClient: client,
    blendLoader: () async => const BlendHomeData(),
    playlistLoader: () async => <dynamic>[],
    activeEventLoader: () async => null,
  ),
);
