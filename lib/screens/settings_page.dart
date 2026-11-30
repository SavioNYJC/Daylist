import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/screens/profile_page.dart';
import 'package:daylist/utils/app_theme_mode.dart';
import 'package:material_ui/material_ui.dart';

import '../components/customappbar.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.profileLoader});

  final Future<Profile?> Function()? profileLoader;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final sectionHeadingStyle = textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    return Scaffold(
      appBar: CustomAppbar(
        title: 'App settings',
        useLiquidGlassBackButton: false,
        titleStyle: textTheme.titleLarge,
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
                      child: Text('Account', style: sectionHeadingStyle),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      leading: const Icon(Icons.person_outline),
                      title: const Text('Account details'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) =>
                                ProfilePage(profileLoader: profileLoader),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('Appearance', style: sectionHeadingStyle),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: isDarkModeEnabled,
                builder: (context, isDarkMode, _) => SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark mode'),
                  subtitle: Text(
                    'Use a darker appearance throughout Daylist',
                    style: textTheme.bodyMedium?.copyWith(fontSize: 14),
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
