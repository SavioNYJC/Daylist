import 'package:daylist/screens/home_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'active event resolves to its playlist date, not the first linked list',
    () {
      final activeEvent = homeActiveEventFromRow({
        'event_name': 'Morning walk',
        'start_time': '2026-12-10T09:00:00+08:00',
        'end_time': '2026-12-10T10:00:00+08:00',
        'completed_at': null,
        'playlist_items': [
          {
            'playlist_id': 'yesterday-playlist',
            'playlists': {'id': 'yesterday-playlist', 'date': '2026-12-09'},
          },
          {
            'playlist_id': 'today-playlist',
            'playlists': {'id': 'today-playlist', 'date': '2026-12-10'},
          },
        ],
      });

      expect(activeEvent?.playlistId, 'today-playlist');
    },
  );
}
