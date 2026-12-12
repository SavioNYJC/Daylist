import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/screens/archive_blends_page.dart';
import 'package:daylist/screens/archive_playlists_page.dart';
import 'package:daylist/services/archive_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ArchivePage extends StatelessWidget {
  const ArchivePage({super.key, this.archiveService});

  final ArchiveService? archiveService;

  @override
  Widget build(BuildContext context) {
    final service = archiveService ?? ArchiveService(Supabase.instance.client);

    return Scaffold(
      // No text fields here: don't re-lay out the page while a sheet's
      // keyboard slides in over it.
      resizeToAvoidBottomInset: false,
      appBar: const CustomAppbar(
        title: 'Archive',
        useLiquidGlassBackButton: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            ListTile(
              key: const ValueKey('archive-blends'),
              leading: const AppIcon(Icons.people_outline),
              title: const Text('Blends'),
              subtitle: const Text('Past shared dates'),
              trailing: const AppIcon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => ArchivedBlendsPage(archiveService: service),
                ),
              ),
            ),
            const Divider(),
            ListTile(
              key: const ValueKey('archive-playlists'),
              leading: const AppIcon(Icons.playlist_play),
              title: const Text('Playlists'),
              subtitle: const Text('Past playlists'),
              trailing: const AppIcon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) =>
                      ArchivedPlaylistsPage(archiveService: service),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
