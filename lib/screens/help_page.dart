import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const supportEmail = 'sidharta.savio@gmail.com';

/// Served by GitHub Pages from docs/privacy.md on main.
final privacyPolicyUrl = Uri.parse(
  'https://savionyjc.github.io/Daylist/privacy',
);

/// The Help & FAQ text. Fill in an answer to show its question; entries with
/// an empty answer are hidden, so unfinished ones never reach users.
/// Sections show in this order; a section with no answered entries is hidden.
const helpSections = <(String, List<(String, String)>)>[
  ('Getting started', [
    (
      'What is Daylist?',
      'Daylist turns each day into a playlist. Add what you are doing as '
          'events, see what is playing right now, tick things off as you go, '
          'and compare plans with friends using Blends.',
    ),
    (
      'How do I create a playlist for a day?',
      'Tap the + button at the bottom right of the home screen, then tap '
          '"New playlist" and pick the day. Each day can have one playlist; '
          'choosing a day that already has one opens it instead.',
    ),
    (
      'How do I add an event to a playlist?',
      'Open the playlist and tap "New". Give the event a name, start and end '
          'time, and optionally an icon, location and notes.',
    ),
  ]),
  ('Playlists & events', [
    (
      'What does "Now playing" show?',
      'The event happening right now, with a bar showing how far through it '
          'you are. Use the arrows to step through the other events, or tap '
          'the card to see the full details.',
    ),
    (
      'How do I mark an event as done, or undo it?',
      "Tap the event's icon in the playlist, or open the event and tap "
          '"Mark as done". Do the same again (the button then says "Undo") to '
          'mark it as not done.',
    ),
    (
      'How do I edit, reorder or delete an event?',
      'Press and hold an event to bring up its menu, where you can mark it '
          'done, edit it or delete it. To change the order, tap the pencil '
          'button at the top of the playlist, drag the events, then save.',
    ),
    (
      'How do I delete a playlist? Can I undo it?',
      'Swipe the playlist to the left and confirm. You can tap "Undo" on the '
          'notification for a few seconds afterwards to bring it back.',
    ),
    (
      'Where do past playlists go?',
      'Once its day is over, a playlist moves to Settings > Archive > '
          'Playlists, where you can still open or delete it.',
    ),
  ]),
  ('Blends', [
    (
      'What is a Blend?',
      "A Blend puts your day next to a friend's, so you can both see when "
          'you are busy or free and plan something together.',
    ),
    (
      'How do I start a Blend with someone?',
      'Tap the + button on the home screen, then "New blend". Enter their '
          'username, choose up to 7 days to compare, add an optional '
          'description and tap "Create". They will get a request to accept.',
    ),
    (
      'Where do I accept or decline a Blend request?',
      'Tap the + button on the home screen, then "Pending blends". Requests '
          'you received are listed with Accept and Decline buttons, and the '
          'ones you sent are listed underneath.',
    ),
    (
      'What can the other person see?',
      'Once a Blend is accepted, they can see the name, time, icon and '
          'done status of your events on the days you chose for the Blend '
          'only. On those days your current or next event also shows on '
          'their home screen. Your other days, locations and notes stay '
          'private.',
    ),
  ]),
  ('Account & privacy', [
    (
      'How do I change my profile icon, name or email?',
      'Go to Settings > Account details. Tap your icon to change it, or edit '
          'your username or email there. A new email only takes effect '
          'after you open the confirmation link sent to it.',
    ),
    (
      "I didn't get the confirmation email. What now?",
      'Check your spam or junk folder, and make sure the address you typed '
          'is right. When changing your email in Account details, you can '
          'tap "Resend link" after a short wait.',
    ),
    (
      'How do I reset my password?',
      'On the log in screen, enter your email and tap "Forgot password?". '
          'Open the link in the email to choose a new password.',
    ),
    (
      'How do I delete my account and data?',
      'Go to Settings > Account details and tap "Delete account". This '
          'permanently deletes your account and its data and cannot be '
          'undone.',
    ),
    (
      'What data does Daylist store?',
      'Your username, email and profile icon; your playlists and events '
          '(names, times, icons, locations, notes and done status); and your '
          'Blends with other people.',
    ),
  ]),
  ('Troubleshooting & contact', [
    (
      "My changes aren't showing up.",
      'Pull down on the home screen or the Pending blends page to refresh. '
          'Check that you are connected to the internet.',
    ),
    (
      'How do I report a bug or suggest a feature?',
      'Tap "Contact us" at the bottom of this page to email us. For a bug, '
          'tell us what you did, what you expected and what happened '
          'instead.',
    ),
  ]),
];

class HelpPage extends StatefulWidget {
  const HelpPage({super.key, this.sections = helpSections});

  final List<(String, List<(String, String)>)> sections;

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  String _query = '';

  /// Answered entries whose question or answer contains every search word.
  List<(String, List<(String, String)>)> get _visible {
    final words = _query.toLowerCase().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    bool matches((String, String) entry) {
      final text = '${entry.$1} ${entry.$2}'.toLowerCase();
      return words.every(text.contains);
    }

    return [
      for (final (title, entries) in widget.sections)
        if (entries.where((e) => e.$2.isNotEmpty && matches(e)).toList()
            case final shown when shown.isNotEmpty)
          (title, shown),
    ];
  }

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
    final visible = _visible;

    return Scaffold(
      appBar: const CustomAppbar(
        title: 'Help & FAQ',
        useLiquidGlassBackButton: false,
      ),
      body: SafeArea(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            TextField(
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search help',
                prefixIcon: AppIcon(Icons.search),
              ),
            ),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  _query.trim().isEmpty
                      ? 'Help articles are coming soon.'
                      : 'No answers match "${_query.trim()}".',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            for (final (title, entries) in visible) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Text(title, style: theme.textTheme.headlineSmall),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              for (final (question, answer) in entries)
                ExpansionTile(
                  // Keyed by question so search results don't inherit
                  // another entry's open/closed state.
                  key: PageStorageKey(question),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(question),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedAlignment: Alignment.centerLeft,
                  children: [Text(answer, style: theme.textTheme.bodyMedium)],
                ),
            ],
            const SizedBox(height: 24),
            const Divider(height: 1, indent: 16, endIndent: 16),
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
    );
  }
}
