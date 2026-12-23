import 'dart:convert';
import 'dart:io';

import 'package:daylist/services/blend_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late List<Map<String, dynamic>> overlapping;
  Uri? overlapQuery;
  Map<String, dynamic>? inserted;

  setUp(() async {
    overlapQuery = null;
    inserted = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      Object? reply;
      if (request.uri.path.endsWith('/profiles')) {
        reply = [
          {'user_id': 'friend', 'username': 'edward'},
        ];
      } else if (request.method == 'GET') {
        overlapQuery = request.uri;
        reply = overlapping;
      } else {
        inserted = jsonDecode(body) as Map<String, dynamic>;
        request.response.statusCode = 201;
      }
      request.response.headers.contentType = ContentType.json;
      if (reply != null) request.response.write(jsonEncode(reply));
      await request.response.close();
    });

    client = SupabaseClient(
      'http://localhost:${server.port}',
      'anon',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    String part(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final expiresAt = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    await client.auth.recoverSession(
      jsonEncode({
        'access_token':
            '${part({'alg': 'HS256'})}.${part({'exp': expiresAt})}.${part('x')}',
        'token_type': 'bearer',
        'refresh_token': 'refresh',
        'expires_at': expiresAt,
        'user': {
          'id': 'me',
          'aud': 'authenticated',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  Future<void> invite() => BlendService(client).inviteByUsername(
    'edward',
    selectedDates: [DateTime(2026, 12, 25), DateTime(2026, 12, 26)],
  );

  test('invites again when no blend shares the selected dates', () async {
    overlapping = [];
    await invite();

    final query = overlapQuery!.queryParameters;
    expect(query['selected_dates'], contains('2026-12-25'));
    expect(query['selected_dates'], startsWith('ov.{'));
    expect(query['or'], contains('and(user1_id.eq.friend,user2_id.eq.me)'));
    expect(inserted!['selected_dates'], ['2026-12-25', '2026-12-26']);
  });

  test('refuses an invitation on already blended dates', () async {
    overlapping = [
      {'status': 'accepted'},
    ];
    await expectLater(invite(), throwsA(isA<BlendServiceException>()));
    expect(inserted, isNull);
  });
}
