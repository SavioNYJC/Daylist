import 'package:daylist/components/swipe_action_tile.dart';
import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/screens/playlist.dart';
import 'package:daylist/services/archive_service.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class ArchivedPlaylistsPage extends StatefulWidget {
  const ArchivedPlaylistsPage({super.key, required this.archiveService});

  final ArchiveService archiveService;

  @override
  State<ArchivedPlaylistsPage> createState() => _ArchivedPlaylistsPageState();
}

class _ArchivedPlaylistsPageState extends State<ArchivedPlaylistsPage> {
  late Future<List<Map<String, dynamic>>> _playlistsFuture;
  final Set<String> _hiddenPlaylistIds = {};
  // Brought back by Undo; these grow back in instead of popping in.
  final Set<String> _restoredPlaylistIds = {};

  @override
  void initState() {
    super.initState();
    _playlistsFuture = afterRouteTransitions(
      widget.archiveService.loadArchivedPlaylists(),
    );
  }

  void _hide(String playlistId) =>
      setState(() => _hiddenPlaylistIds.add(playlistId));

  void _restore(String playlistId) {
    if (!mounted) return;
    setState(() {
      _hiddenPlaylistIds.remove(playlistId);
      _restoredPlaylistIds.add(playlistId);
    });
  }

  /// Swiped left and confirmed: hidden now, deleted for real only once the
  /// Undo window closes.
  void _delete(String playlistId) {
    _hide(playlistId);
    var undone = false;
    // shortcut: if the app is closed during the Undo window the playlist
    // isn't deleted; move deletion server-side if that matters.
    showAppSnackBar(
      context,
      'Playlist deleted',
      icon: Icons.delete_outline,
      onUndo: () {
        undone = true;
        _restore(playlistId);
      },
    ).closed.then((_) async {
      if (undone) return;
      try {
        await widget.archiveService.deletePlaylist(playlistId);
      } catch (error) {
        debugPrint('Deleting archived playlist failed: $error');
        _restore(playlistId);
        if (mounted) showAppSnackBar(context, _errorMessage(error));
      }
    });
  }

  String _errorMessage(Object error) {
    if (error is ArchiveServiceException) return error.message;
    return userFacingError(error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // No text fields here: don't re-lay out the page while a sheet's
      // keyboard slides in over it.
      resizeToAvoidBottomInset: false,
      appBar: const CustomAppbar(
        title: 'Archived playlists',
        useLiquidGlassBackButton: false,
      ),
      body: SafeArea(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _playlistsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_errorMessage(snapshot.error!)),
                ),
              );
            }

            final playlists = (snapshot.data ?? const [])
                .where(
                  (playlist) =>
                      !_hiddenPlaylistIds.contains(playlist['id'] as String),
                )
                .toList();
            if (playlists.isEmpty) {
              return const Center(child: Text('No archived playlists.'));
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              itemCount: playlists.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                final playlistId = playlist['id'] as String;
                final date = DateTime.parse(playlist['date'] as String)
                    .toLocal();
                final colors = Theme.of(context).colorScheme;
                return AppearTransition(
                  key: ValueKey(playlistId),
                  animate: _restoredPlaylistIds.contains(playlistId),
                  child: SwipeActionTile(
                    key: ValueKey('swipe-$playlistId'),
                    left: SwipeAction(
                      icon: Icons.delete_outline,
                      label: 'Delete',
                      color: colors.error,
                      confirm: () => confirmPlaylistDelete(context),
                      onSwiped: () => _delete(playlistId),
                    ),
                    child: ListTile(
                      leading: const AppIcon(Icons.calendar_month),
                      title: Text(DateFormat('d MMMM yyyy').format(date)),
                      subtitle: Text(playlist['playlist_name'] as String),
                      onTap: () => Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => Playlist(playlistId: playlistId),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
