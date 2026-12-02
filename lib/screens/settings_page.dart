import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/screens/profile_page.dart';
import 'package:daylist/utils/app_theme_mode.dart';
import 'package:material_ui/material_ui.dart';

import '../components/customappbar.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.profileLoader});

  final Future<Profile?> Function()? profileLoader;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppbar(
        title: 'App settings',
        useLiquidGlassBackButton: false,
      ),
      body: SafeArea(
        child: ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        'Account',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    _AccountTile(profileLoader: profileLoader),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Appearance',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: isDarkModeEnabled,
                builder: (context, isDarkMode, _) => SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: Text(
                    'Dark mode',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  subtitle: Text(
                    'Use a darker appearance throughout Daylist',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontSize: 16),
                  ),
                  value: isDarkMode,
                  onChanged: (enabled) async {
                    try {
                      await setDarkModeEnabled(enabled);
                    } on StateError catch (error) {
                      debugPrint(
                        'Saving the dark mode preference failed: $error',
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Could not save your appearance setting.',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountTile extends StatefulWidget {
  const _AccountTile({this.profileLoader});

  final Future<Profile?> Function()? profileLoader;

  @override
  State<_AccountTile> createState() => _AccountTileState();
}

class _AccountTileState extends State<_AccountTile> {
  late Future<Profile?> _profile = _load();

  Future<Profile?> _load() => (widget.profileLoader ?? loadCurrentProfile)();

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: FutureBuilder<Profile?>(
        future: _profile,
        builder: (context, snapshot) {
          final profile = snapshot.data;
          // Plain icon while loading or if the profile can't be fetched.
          if (profile == null) return const Icon(Icons.person_outline);
          return ProfileAvatar(
            username: profile.username,
            avatar: profile.avatar,
            radius: 16,
          );
        },
      ),
      title: const Text('Account details'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await Navigator.of(context).push(
          CupertinoPageRoute<void>(
            builder: (_) => ProfilePage(profileLoader: widget.profileLoader),
          ),
        );
        // Pick up a profile icon changed on the profile page.
        if (mounted) {
          setState(() {
            _profile = _load();
          });
        }
      },
    );
  }
}
