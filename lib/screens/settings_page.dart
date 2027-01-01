import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/screens/archive_page.dart';
import 'package:daylist/screens/help_page.dart';
import 'package:daylist/screens/profile_page.dart';
import 'package:daylist/services/archive_service.dart';
import 'package:daylist/utils/app_theme_mode.dart';
import 'package:daylist/utils/appearance_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'dart:io';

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
                leading: const AppIcon(Icons.wallpaper_outlined),
                title: const Text('Background'),
                subtitle: Text(
                  'Section backgrounds, foreground opacity and palette',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                trailing: const AppIcon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => const BackgroundSettingsPage(),
                  ),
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

class BackgroundSettingsPage extends StatefulWidget {
  const BackgroundSettingsPage({super.key});

  @override
  State<BackgroundSettingsPage> createState() => _BackgroundSettingsPageState();
}

class _BackgroundSettingsPageState extends State<BackgroundSettingsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final ImagePicker _picker = ImagePicker();

  static const _sixteenColours = <Color>[
    Color(0xFF8476A7),
    Color(0xFF404B6C),
    Color(0xFF2F4B7C),
    Color(0xFF377D6A),
    Color(0xFF5B8A72),
    Color(0xFF8A8D3F),
    Color(0xFFB87932),
    Color(0xFFC6674A),
    Color(0xFFB44C68),
    Color(0xFF9A4D78),
    Color(0xFF7A4EA3),
    Color(0xFF5F62A8),
    Color(0xFF4A78A8),
    Color(0xFF3E8A9A),
    Color(0xFF6D7F84),
    Color(0xFF4F5159),
  ];

  static const _extraColours = <Color>[
    Color(0xFFBEC5FF),
    Color(0xFF86BBD8),
    Color(0xFF84C9C1),
    Color(0xFFA8D5BA),
    Color(0xFFD5DE82),
    Color(0xFFF2D49B),
    Color(0xFFEFB08C),
    Color(0xFFE89AA5),
    Color(0xFFD4A5C6),
    Color(0xFFC2A7D8),
    Color(0xFF9DB5E8),
    Color(0xFF91C4DE),
    Color(0xFF8FC0A5),
    Color(0xFFC6B8A5),
    Color(0xFFB8B5C3),
    Color(0xFF8F9299),
  ];

  bool _showThirtyTwo = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _pickBackground() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image == null || !mounted) return;
    try {
      await setCustomBackground(image.path);
    } on StateError catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, 'Could not save the background.');
      debugPrint('Saving background failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: CustomAppbar(
        title: 'Background',
        useLiquidGlassBackButton: false,
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            labelColor: theme.colorScheme.primary,
            tabs: const [
              Tab(text: 'Background'),
              Tab(text: 'Palette'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [_buildSectionsTab(), _buildPaletteTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionsTab() {
    return ValueListenableBuilder<String?>(
      valueListenable: customBackgroundPath,
      builder: (context, backgroundPath, _) {
        return ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              const Text(
                'Built-in backgrounds',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.25,
                ),
                itemCount: AppearancePresets.labels.length,
                itemBuilder: (context, index) {
                  final preset = AppearancePresets.labels.entries.elementAt(
                    index,
                  );
                  final selected = backgroundPath == preset.key;
                  return InkWell(
                    onTap: () => setCustomBackground(preset.key),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: AppearancePresets.gradients[preset.key]!,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: selected
                            ? Border.all(
                                color: Theme.of(context).colorScheme.primary,
                                width: 3,
                              )
                            : null,
                      ),
                      alignment: Alignment.bottomLeft,
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        preset.value,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              _SectionBackgroundTile(
                label: 'All playlist and blend views',
                backgroundPath: backgroundPath,
                onPick: _pickBackground,
                onRemove: () => setCustomBackground(null),
              ),
              ValueListenableBuilder<double>(
                valueListenable: eventCardOpacity,
                builder: (context, cardOpacity, _) => Card(
                  margin: const EdgeInsets.only(top: 4),
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('Event card opacity'),
                        subtitle: const Text('Adjust event card transparency'),
                        trailing: Text('${(cardOpacity * 100).round()}%'),
                      ),
                      Slider(
                        value: cardOpacity,
                        min: 0.5,
                        max: 1,
                        divisions: 50,
                        onChanged: (value) => setEventCardOpacity(value),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPaletteTab() {
    final colours = _showThirtyTwo
        ? <Color>[..._sixteenColours, ..._extraColours]
        : _sixteenColours;
    return ValueListenableBuilder<Color?>(
      valueListenable: paletteAccent,
      builder: (context, selected, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('16')),
                ButtonSegment(value: true, label: Text('32')),
              ],
              selected: {_showThirtyTwo},
              onSelectionChanged: (selection) {
                setState(() => _showThirtyTwo = selection.first);
              },
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: colours.length,
              itemBuilder: (context, index) {
                final colour = colours[index];
                final isSelected = selected?.toARGB32() == colour.toARGB32();
                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: 'Palette colour ${index + 1}',
                  child: InkWell(
                    onTap: () => setPaletteAccent(colour),
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      decoration: BoxDecoration(
                        color: colour,
                        shape: BoxShape.circle,
                        border: isSelected
                            ? Border.all(
                                color: Theme.of(context).colorScheme.onSurface,
                                width: 3,
                              )
                            : null,
                      ),
                      child: isSelected
                          ? Icon(
                              Icons.check,
                              color: Theme.of(context).colorScheme.surface,
                            )
                          : null,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            if (selected != null)
              TextButton.icon(
                onPressed: () => setPaletteAccent(null),
                icon: const Icon(Icons.restart_alt),
                label: const Text('Restore original palette'),
              ),
          ],
        );
      },
    );
  }
}

class _SectionBackgroundTile extends StatelessWidget {
  const _SectionBackgroundTile({
    required this.label,
    required this.backgroundPath,
    required this.onPick,
    required this.onRemove,
  });

  final String label;
  final String? backgroundPath;
  final VoidCallback onPick;
  final Future<void> Function() onRemove;

  @override
  Widget build(BuildContext context) {
    final isPreset =
        backgroundPath != null &&
        AppearancePresets.gradients.containsKey(backgroundPath);
    final hasBackground =
        isPreset ||
        (backgroundPath != null && File(backgroundPath!).existsSync());
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isPreset)
            SizedBox(
              height: 96,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppearancePresets.gradients[backgroundPath!]!,
                  ),
                ),
              ),
            )
          else if (hasBackground)
            SizedBox(
              height: 96,
              width: double.infinity,
              child: Image.file(File(backgroundPath!), fit: BoxFit.cover),
            ),
          ListTile(
            title: Text(label),
            subtitle: Text(hasBackground ? 'Custom background' : 'Original'),
            trailing: TextButton(
              onPressed: onPick,
              child: Text(hasBackground ? 'Change' : 'Choose'),
            ),
          ),
          if (hasBackground) ...[
            TextButton.icon(
              onPressed: onRemove,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Restore original background'),
            ),
          ],
        ],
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
