import 'dart:convert';
import 'dart:io';

import 'package:daylist/services/playlist_event_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('writes', () {
    late HttpServer server;
    late SupabaseClient client;
    late List<(String, Object?)> requests;
    var status = 204;

    setUp(() async {
      requests = [];
      status = 204;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final body = await utf8.decodeStream(request);
        requests.add((
          '${request.method} ${request.uri.path}',
          body.isEmpty ? null : jsonDecode(body),
        ));
        request.response.statusCode = status;
        if (status >= 400) {
          request.response.headers.contentType = ContentType.json;
          request.response.write('{"message": "failed", "code": "P0001"}');
        }
        await request.response.close();
      });
      client = SupabaseClient(
        'http://localhost:${server.port}',
        'anon',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
    });

    tearDown(() async {
      await client.dispose();
      await server.close(force: true);
    });

    test('a new order is saved in one request and failures surface', () async {
      final service = PlaylistEventService('playlist', client: client);
      final events = [
        for (final id in ['b', 'a'])
          {'id': id, 'start_time': 's$id', 'end_time': 'e$id', 'x': 1},
      ];
      await service.saveOrder(events);
      final (path, body) = requests.single;
      expect(path, 'POST /rest/v1/rpc/reorder_playlist');
      expect(body, {
        'target_playlist': 'playlist',
        'new_order': [
          {'id': 'b', 'start_time': 'sb', 'end_time': 'eb'},
          {'id': 'a', 'start_time': 'sa', 'end_time': 'ea'},
        ],
      });

      status = 400;
      await expectLater(
        service.saveOrder(events),
        throwsA(isA<PostgrestException>()),
      );
    });

    test('deleting an event removes the event itself too', () async {
      await PlaylistEventService('playlist', client: client).deleteEvent('a');
      expect(requests.map((request) => request.$1), [
        'DELETE /rest/v1/playlist_items',
        'DELETE /rest/v1/events',
      ]);
    });
  });

  test('events are ordered by ascending start time, not playlist position', () {
    final events = eventsInChronologicalOrder([
      {
        'id': 'later',
        'start_time': '2026-12-05T11:00:00.000Z',
        'playlist_items': [
          {'position': 0},
        ],
      },
      {
        'id': 'earlier',
        'start_time': '2026-12-05T09:00:00.000Z',
        'playlist_items': [
          {'position': 1},
        ],
      },
    ]);

    expect(events.map((event) => event['id']), ['earlier', 'later']);
  });

  test('events with the same start time have a stable order', () {
    final events = eventsInChronologicalOrder([
      {'id': 'event-b', 'start_time': '2026-12-05T09:00:00.000Z'},
      {'id': 'event-a', 'start_time': '2026-12-05T09:00:00.000Z'},
    ]);

    expect(events.map((event) => event['id']), ['event-a', 'event-b']);
  });
}
