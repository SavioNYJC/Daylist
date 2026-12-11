import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/screens/blend_page.dart';
import 'package:daylist/services/archive_service.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class ArchivedBlendsPage extends StatefulWidget {
  const ArchivedBlendsPage({super.key, required this.archiveService});

  final ArchiveService archiveService;

  @override
  State<ArchivedBlendsPage> createState() => _ArchivedBlendsPageState();
}

class _ArchivedBlendsPageState extends State<ArchivedBlendsPage> {
  late Future<List<BlendConnection>> _blendsFuture;
  final Set<String> _deletingBlendKeys = {};
  final Set<String> _deletedBlendKeys = {};

  @override
  void initState() {
    super.initState();
    _blendsFuture = afterRouteTransitions(
      widget.archiveService.loadArchivedBlends(),
    );
  }

  String _blendKey(BlendConnection connection) =>
      '${connection.user1Id}:${connection.user2Id}';

  String _dateSummary(BlendConnection connection) {
    final dates = connection.selectedDates.toList()
      ..sort((first, second) => first.compareTo(second));
    return dates
        .map((date) => DateFormat('d MMM yyyy').format(date))
        .join(', ');
  }

  Future<void> _deleteBlend(BlendConnection connection) async {
    final blendKey = _blendKey(connection);
    if (_deletingBlendKeys.contains(blendKey)) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Blend from your archive?'),
        content: const Text(
          'It will be removed from your account only. The other person will '
          'still have access to this Blend.',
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

    setState(() => _deletingBlendKeys.add(blendKey));
    try {
      await widget.archiveService.hideBlend(connection);
      if (!mounted) return;
      setState(() => _deletedBlendKeys.add(blendKey));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Blend deleted.')));
    } catch (error) {
      debugPrint('Deleting archived Blend failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_errorMessage(error))));
    } finally {
      if (mounted) {
        setState(() => _deletingBlendKeys.remove(blendKey));
      }
    }
  }

  String _errorMessage(Object error) {
    if (error is ArchiveServiceException) return error.message;
    if (error is BlendServiceException) return error.message;
    return userFacingError(error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // No text fields here: don't re-lay out the page while a sheet's
      // keyboard slides in over it.
      resizeToAvoidBottomInset: false,
      appBar: const CustomAppbar(
        title: 'Archived blends',
        useLiquidGlassBackButton: false,
      ),
      body: SafeArea(
        child: FutureBuilder<List<BlendConnection>>(
          future: _blendsFuture,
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

            final blends = (snapshot.data ?? const <BlendConnection>[])
                .where(
                  (connection) =>
                      !_deletedBlendKeys.contains(_blendKey(connection)),
                )
                .toList();
            if (blends.isEmpty) {
              return const Center(child: Text('No archived blends.'));
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              itemCount: blends.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final connection = blends[index];
                final key = _blendKey(connection);
                return ListTile(
                  key: ValueKey(key),
                  leading: ProfileAvatar(
                    username: connection.otherUsername,
                    avatar: connection.otherAvatar,
                    radius: 24,
                  ),
                  title: Text('You + ${connection.otherUsername}'),
                  subtitle: Text(
                    _dateSummary(connection),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (_) => BlendPage(connection: connection),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete Blend permanently',
                    onPressed: _deletingBlendKeys.contains(key)
                        ? null
                        : () => _deleteBlend(connection),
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
