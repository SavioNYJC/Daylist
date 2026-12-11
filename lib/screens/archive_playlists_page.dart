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
  final Set<String> _deletingPlaylistIds = {};
  final Set<String> _deletedPlaylistIds = {};

  @override
  void initState() {
    super.initState();
    _playlistsFuture = afterRouteTransitions(
      widget.archiveService.loadArchivedPlaylists(),
    );
  }

  Future<void> _deletePlaylist(Map<String, dynamic> playlist) async {
    final playlistId = playlist['id'] as String;
    if (_deletingPlaylistIds.contains(playlistId)) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete playlist permanently?'),
        content: const Text(
          'This playlist and its events will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() => _deletingPlaylistIds.add(playlistId));
    try {
      await widget.archiveService.deletePlaylist(playlistId);
      if (!mounted) return;
      setState(() => _deletedPlaylistIds.add(playlistId));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Playlist deleted.')));
    } catch (error) {
      debugPrint('Deleting archived playlist failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_errorMessage(error))));
    } finally {
      if (mounted) {
        setState(() => _deletingPlaylistIds.remove(playlistId));
      }
    }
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
                      !_deletedPlaylistIds.contains(playlist['id'] as String),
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
                return ListTile(
                  key: ValueKey(playlistId),
                  leading: const AppIcon(Icons.calendar_month),
                  title: Text(DateFormat('d MMMM yyyy').format(date)),
                  subtitle: Text(playlist['playlist_name'] as String),
                  onTap: () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => Playlist(playlistId: playlistId),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete playlist permanently',
                    onPressed: _deletingPlaylistIds.contains(playlistId)
                        ? null
                        : () => _deletePlaylist(playlist),
                    icon: AppIcon(
                      Icons.delete_forever_outlined,
                      color: Theme.of(context).colorScheme.error,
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
