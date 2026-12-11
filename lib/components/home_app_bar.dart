import 'package:daylist/components/glass.dart';
import 'package:daylist/screens/settings_page.dart';
import 'package:daylist/utils/themes.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';

class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeAppBar({
    super.key,
    required this.title,
    required this.titleSize,
    this.activeEventName,
    this.hasPlaylistForToday,
    this.activeEventIcon,
    this.activeEventLoading = false,
    this.activeEventError = false,
    this.onActiveEventTap,
  });

  final String title;
  final String titleSize;
  final String? activeEventName;
  final Future<bool>? hasPlaylistForToday;
  final IconData? activeEventIcon;
  final bool activeEventLoading;
  final bool activeEventError;
  final VoidCallback? onActiveEventTap;

  @override
  Size get preferredSize => const Size.fromHeight(310);

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    // Settings button + Your Mix card share one screen copy.
    return GlassGroup(
      child: SizedBox(
        height: preferredSize.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDarkMode
                  ? const [Color(0xFF171827), Color(0xFF242338)]
                  : const [Color(0xFF38415C), Color(0xFFD1DBFA)],
              stops: [0, 0.4],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 50),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    const Spacer(),
                    GlassLens(
                      child: IconButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) => const SettingsPage(),
                            ),
                          );
                        },
                        icon: AppIcon(
                          Icons.settings_outlined,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 16, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 8, bottom: 20),
                        child: Text(
                          'Your Mix',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 120),
                          child: GlassLens(
                            style: isDarkMode
                                ? glassCardStyle.copyWith(
                                    color: const Color(0xEE202027),
                                  )
                                : glassCardStyle,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: onActiveEventTap,
                                borderRadius: BorderRadius.circular(28),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: ListTile(
                                    isThreeLine: true,
                                    title: FutureBuilder<bool>(
                                      future: hasPlaylistForToday,
                                      builder: (context, playlistSnapshot) =>
                                          Text(
                                            activeEventError
                                                ? 'Schedule unavailable'
                                                : activeEventLoading
                                                ? 'Checking schedule'
                                                : activeEventName == null
                                                ? playlistSnapshot.data == false
                                                      ? 'No playlist for today :('
                                                      : 'No active events'
                                                : 'Currently active',
                                            style: Theme.of(context)
                                                .textTheme
                                                .headlineSmall!
                                                .apply(fontWeightDelta: 1),
                                          ),
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          if (activeEventLoading)
                                            const SizedBox(
                                              width: 25,
                                              height: 25,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          else
                                            AppIcon(
                                              activeEventIcon ??
                                                  Icons.event_note,
                                              size: 30,
                                            ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              activeEventError
                                                  ? 'Could not load your current event'
                                                  : activeEventLoading
                                                  ? 'Loading your schedule…'
                                                  : activeEventName ?? 'Nothing is scheduled right now',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium!
                                                  .copyWith(
                                                    fontSize: AppFontSize.body,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
