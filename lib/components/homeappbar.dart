import 'package:daylist/screens/settings_page.dart';
import 'package:daylist/utils/themes.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeAppBar({
    super.key,
    required this.title,
    required this.titleSize,
    this.activeEventName,
    this.activeEventIcon,
    this.activeEventLoading = false,
    this.activeEventError = false,
    this.onActiveEventTap,
  });

  final String title;
  final String titleSize;
  final String? activeEventName;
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
              onPressed: () {
                Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => const SettingsPage(),
                  ),
                );
              },
              icon: Icon(
                Icons.settings_outlined,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),

          Positioned(
            left: 32,
            bottom: 170,
            child: Text(
              'Your Mix',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),

          Positioned(
            left: 24,
            bottom: 22,
            child: SizedBox(
              width: MediaQuery.of(context).size.width - 40,
              height: 120,
              child: LiquidGlassLens(
                style: isDarkMode
                    ? glassCardStyle.copyWith(color: const Color(0xEE202027))
                    : glassCardStyle,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onActiveEventTap,
                    borderRadius: BorderRadius.circular(28),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: ListTile(
                        trailing: LiquidGlassLens(
                          style: const LiquidGlassStyle(
                            color: Color(0xFF0088FF),
                          ),
                          child: IconButton(
                            tooltip: 'Open active event',
                            onPressed: onActiveEventTap,
                            icon: const Icon(
                              Icons.arrow_forward,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                        title: Text(
                          activeEventError
                              ? 'Schedule unavailable'
                              : activeEventLoading
                              ? 'Checking schedule'
                              : activeEventName == null
                              ? 'No active events'
                              : 'Currently active',
                          style: Theme.of(context).textTheme.headlineSmall,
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
                                Icon(
                                  activeEventIcon ?? Icons.event_note,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  size: 30,
                                ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  activeEventError
                                      ? 'Could not load your current event'
                                      : activeEventLoading
                                      ? 'Loading your schedule…'
                                      : activeEventName ??
                                            'Nothing is scheduled right now',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium!
                                      .copyWith(fontSize: AppFontSize.title),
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
    );
  }
}
