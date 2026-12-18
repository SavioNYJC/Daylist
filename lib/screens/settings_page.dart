import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/screens/archive_page.dart';
import 'package:daylist/screens/help_page.dart';
import 'package:daylist/screens/profile_page.dart';
import 'package:daylist/services/archive_service.dart';
import 'package:daylist/utils/app_theme_mode.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/custom_app_bar.dart';

import 'package:daylist/components/app_icon.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.profileLoader,
    this.archiveService,
    this.showBackButton = true,
  });

  final Future<Profile?> Function()? profileLoader;
  final ArchiveService? archiveService;

  /// False when the page is a tab of the home screen rather than pushed.
  final bool showBackButton;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Future<void> _contactUs() async {
    final opened = await launchUrl(
      Uri(
        scheme: 'mailto',
        path: supportEmail,
        query: 'subject=${Uri.encodeComponent('Daylist support')}',
      ),
    ).catchError((Object _) => false);
    if (!opened && mounted) {
      showAppSnackBar(
        context,
        'No email app found. Email us at $supportEmail.',
        icon: Icons.mail_outline,
      );
    }
  }

  Future<void> _openPrivacyPolicy() async {
    final opened = await launchUrl(
      privacyPolicyUrl,
      mode: LaunchMode.externalApplication,
    ).catchError((Object _) => false);
    if (!opened && mounted) {
      showAppSnackBar(context, 'Could not open the privacy policy.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      // No text fields here: don't re-lay out the page while a sheet's
      // keyboard slides in over it.
      resizeToAvoidBottomInset: false,
      appBar: CustomAppbar(
        title: 'App settings',
        useLiquidGlassBackButton: false,
        noBackButton: !widget.showBackButton,
      ),
      body: SafeArea(
        child: ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              const _SectionHeader('Account'),
              _AccountTile(profileLoader: widget.profileLoader),
              const SizedBox(height: 24),
              const _SectionHeader('Appearance'),
              ValueListenableBuilder<bool>(
                valueListenable: isDarkModeEnabled,
                builder: (context, isDarkMode, _) => SwitchListTile(
                  secondary: const AppIcon(Icons.dark_mode_outlined),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  title: Text(
                    'Dark mode',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  subtitle: Text(
                    'Use a darker appearance throughout Daylist',
                    style: Theme.of(context).textTheme.bodyMedium,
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
                      showAppSnackBar(
                        context,
                        'Could not save your appearance setting.',
                      );
                    }
                  },
                ),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const AppIcon(Icons.archive_outlined),
                title: const Text('Archive'),
                subtitle: Text(
                  'Past blends and playlists',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                trailing: const AppIcon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) =>
                        ArchivePage(archiveService: widget.archiveService),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const _SectionHeader('Support'),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const AppIcon(Icons.help_outline),
                title: const Text('Help & FAQ'),
                subtitle: Text(
                  'How Daylist works and answers to common questions',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                trailing: const AppIcon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(builder: (_) => const HelpPage()),
                ),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const AppIcon(Icons.mail_outline),
                title: const Text('Contact us'),
                subtitle: Text(
                  "Can't find an answer? Email $supportEmail",
                  style: theme.textTheme.bodyMedium,
                ),
                trailing: const AppIcon(Icons.chevron_right),
                onTap: _contactUs,
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                leading: const AppIcon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                subtitle: Text(
                  'What Daylist stores and who can see it',
                  style: theme.textTheme.bodyMedium,
                ),
                trailing: const AppIcon(Icons.open_in_new),
                onTap: _openPrivacyPolicy,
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
  late Future<Profile?> _profile = afterRouteTransitions(_load());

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
          if (profile == null) return const AppIcon(Icons.person_outline);
          return ProfileAvatar(
            username: profile.username,
            avatar: profile.avatar,
            radius: 16,
          );
        },
      ),
      title: const Text('Account details'),
      trailing: const AppIcon(Icons.chevron_right),
      onTap: () async {
        await Navigator.of(context).push(
          CupertinoPageRoute<void>(
            builder: (_) => ProfilePage(profileLoader: widget.profileLoader),
          ),
        );
        // Pick up a profile icon changed on the profile page, once the
        // slide back has finished.
        await routeTransitionsSettled();
        if (!mounted) return;
        if (widget.profileLoader == null &&
            Supabase.instance.client.auth.currentUser == null) {
          return;
        }
        final profileFuture = _load();
        setState(() {
          _profile = profileFuture;
        });
      },
    );
  }
}

/// Same header + divider for every settings section so they line up.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }
}
