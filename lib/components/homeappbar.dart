import 'package:daylist/screens/settings_page.dart';
import 'package:daylist/utils/themes.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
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
  Size get preferredSize => const Size.fromHeight(320);

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Container(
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
      child: Stack(
        children: [
          Positioned(
            right: 24,
            top: 70,
            child: IconButton(
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFE0E0E0),
                side: const BorderSide(color: Color(0xFF505050), width: 1.2),
                shape: const CircleBorder(),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => const SettingsPage(),
                  ),
                );
              },
              icon: const AppIcon(
                Icons.settings_outlined,
                color: Color(0xFF424242),
              ),
            ),
          ),

          Positioned(
            left: 24,
            right: 16,
            bottom: 22,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 28),
                  child: Text(
                    'Your Mix',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 120),
                  child: LiquidGlassLens(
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
                            trailing: FutureBuilder<bool>(
                              future: hasPlaylistForToday,
                              builder: (context, playlistSnapshot) {
                                if (playlistSnapshot.data != false) {
                                  return LiquidGlassLens(
                                    style: const LiquidGlassStyle(
                                      color: Color(0xFF0088FF),
                                    ),
                                    child: IconButton(
                                      tooltip: 'Open active event',
                                      onPressed: onActiveEventTap,
                                      icon: const AppIcon(
                                        Icons.arrow_forward,
                                        color: Colors.white,
                                        size: 30,
                                      ),
                                    ),
                                  );
                                } else {
                                  return SizedBox.shrink();
                                }
                              },
                            ),
                            title: FutureBuilder<bool>(
                              future: hasPlaylistForToday,
                              builder: (context, playlistSnapshot) => Text(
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
                                    .headlineSmall,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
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
                                      activeEventIcon ?? Icons.event_note,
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
                                          .copyWith(fontSize: AppFontSize.body),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
