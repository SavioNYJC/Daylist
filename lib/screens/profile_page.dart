import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:daylist/components/glass.dart';
import 'dart:async';

import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/components/editable_detail_tile.dart';
import 'package:daylist/components/email_verification_panel.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/utils/auth_redirect.dart';
import 'package:daylist/utils/themes.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Profile {
  const Profile({
    required this.userId,
    this.username,
    this.email,
    this.pendingEmail,
    this.avatar = const AvatarInfo(),
  });

  final String userId;
  final String? username;
  final String? email;

  /// The address an email change is waiting to be confirmed for.
  final String? pendingEmail;
  final AvatarInfo avatar;

  factory Profile.fromMap(
    Map<String, dynamic> row, {
    String? email,
    String? pendingEmail,
  }) {
    return Profile(
      userId: row['user_id'] as String,
      username: row['username'] as String?,
      email: email,
      pendingEmail: pendingEmail,
      avatar: AvatarInfo.fromRow(row),
    );
  }
}

/// Loads the signed-in user's profile row.
Future<Profile?> loadCurrentProfile() async {
  final client = Supabase.instance.client;
  final cachedUser = client.auth.currentUser;
  if (cachedUser == null) {
    throw StateError('You must be signed in to view your profile');
  }
  var user = cachedUser;
  // The cached user can lag behind a pending email change (e.g. a slow
  // updateUser reply), so ask the server; fall back to the cache offline.
  try {
    user = (await client.auth.getUser()).user ?? cachedUser;
  } on AuthException catch (error) {
    debugPrint('Could not refresh account details: $error');
  }

  final row = await client
      .from('profiles')
      .select('user_id, username, $avatarColumns')
      .eq('user_id', user.id)
      .maybeSingle();

  final pendingEmail = user.newEmail;
  return row == null
      ? null
      : Profile.fromMap(
          row,
          email: user.email,
          pendingEmail: pendingEmail == null || pendingEmail.isEmpty
              ? null
              : pendingEmail,
        );
}

const _authTimeout = Duration(seconds: 15);
const _timeoutMessage =
    'The server is taking too long to respond. Check your connection and '
    'try again.';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.profileLoader});

  final Future<Profile?> Function()? profileLoader;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Future<Profile?> _profile = afterRouteTransitions(_loadProfile());
  StreamSubscription<AuthState>? _authSubscription;
  bool _isDeletingAccount = false;

  /// A pending email change the user chose not to confirm; its panel stays
  /// hidden (also across visits) unless they start a new change.
  String? _dismissedEmailChange;
  static const _dismissedEmailChangeKey = 'dismissed_email_change';
  bool _isSavingAvatar = false;

  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: _recheckPendingEmail,
  );

  @override
  void initState() {
    super.initState();
    _lifecycle; // Created lazily; touch it so it starts listening.
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _authSubscription?.cancel();
    super.dispose();
  }

  /// The confirmation link is often opened in a mail app or on another
  /// device; re-check when the user comes back so the page updates itself.
  Future<void> _recheckPendingEmail() async {
    if (widget.profileLoader != null) return; // Tests run without Supabase.
    final profile = await _profile.catchError((Object _) => null);
    if (profile?.pendingEmail case final pendingEmail?) {
      await _checkEmailChange(pendingEmail);
    }
  }

  Future<Profile?> _loadProfile() async {
    if (widget.profileLoader case final loader?) return loader();
    final profile = await loadCurrentProfile();
    try {
      final preferences = await SharedPreferences.getInstance();
      _dismissedEmailChange = preferences.getString(_dismissedEmailChangeKey);
    } catch (error) {
      debugPrint('Could not read dismissed email change: $error');
    }
    // Picks up an email change confirmed through the link in the email.
    // Subscribed after a successful load, so Supabase is known to be ready.
    _authSubscription ??= Supabase.instance.client.auth.onAuthStateChange
        .listen((state) {
          if (state.event != AuthChangeEvent.signedOut) _reload();
        });
    return profile;
  }

  void _reload() {
    if (!mounted) return;
    // Block body: an arrow would return the Future, which setState rejects.
    setState(() {
      _profile = _loadProfile();
    });
  }

  void _showInfo(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editAvatar(Profile profile) async {
    final edit = await showAvatarEditor(
      context,
      username: profile.username,
      current: profile.avatar,
    );
    if (edit == null || !mounted) return;

    setState(() => _isSavingAvatar = true);
    try {
      final client = Supabase.instance.client;
      final bucket = client.storage.from('avatars');
      // One fixed path per user, so a new upload replaces the old photo.
      final path = '${profile.userId}/avatar';
      var photoUrl = profile.avatar.photoUrl;

      if (edit.newPhotoBytes case final bytes?) {
        final ext = edit.newPhotoExtension;
        await bucket.uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            upsert: true,
            contentType: 'image/${ext == 'jpg' ? 'jpeg' : ext}',
          ),
        );
        // Version query busts image caches that still hold the old photo.
        photoUrl =
            '${bucket.getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      } else if (edit.removePhoto) {
        await bucket.remove([path]);
        photoUrl = null;
      }

      await client
          .from('profiles')
          .update({
            'avatar_url': photoUrl,
            'avatar_icon': edit.iconCodepoint,
            'avatar_color': edit.colorValue,
          })
          .eq('user_id', profile.userId);

      _reload();
    } catch (error) {
      debugPrint('Saving profile icon failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not save your profile icon. ${userFacingError(error)}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSavingAvatar = false);
    }
  }

  // ---------------------------------------------------------------- username

  Future<String?> _saveUsername(Profile profile, String username) async {
    if (username.isEmpty) return 'Please enter a username.';
    final client = Supabase.instance.client;
    try {
      final isSameName =
          username.toLowerCase() ==
          (profile.username ?? '').trim().toLowerCase();
      // A case-only change is the user's own name, so it is always free.
      if (!isSameName) {
        final isAvailable = await client.rpc(
          'is_username_available',
          params: {'candidate_username': username},
        );
        if (isAvailable != true) {
          return 'That username is already taken. Please choose another.';
        }
      }

      final updated = await client
          .from('profiles')
          .update({'username': username})
          .eq('user_id', profile.userId)
          .select('user_id')
          .maybeSingle();
      if (updated == null) {
        return 'Could not save your username. Please try again.';
      }
    } on PostgrestException catch (error) {
      debugPrint('Username update failed: $error');
      return userFacingError(error);
    }

    _reload();
    if (mounted) _showInfo('Username updated.');
    return null;
  }

  // ------------------------------------------------------------------- email

  Future<String?> _saveEmail(Profile profile, String email) async {
    if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address.';
    if (email.toLowerCase() == profile.email?.toLowerCase()) {
      return 'That is already your email address.';
    }

    try {
      // Supabase only answers once the email has been handed to its mail
      // server, which can hang; don't leave the spinner up forever.
      await Supabase.instance.client.auth
          .updateUser(
            UserAttributes(email: email),
            emailRedirectTo: authRedirectUrl,
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      debugPrint('Email update timed out');
      // The request may still have gone through; the reload shows the
      // confirmation panel if it did.
      _reload();
      return 'Still sending the confirmation email. The code panel will '
          'appear here once it is sent; if nothing arrives in a few '
          'minutes, try again.';
    } on AuthException catch (error) {
      debugPrint('Email update failed: $error');
      return userFacingError(error);
    }
    await _setDismissedEmailChange(null);
    _reload();
    return null;
  }

  Future<PanelMessage?> _checkEmailChange(
    String pendingEmail, {
    String stillPending =
        'Not confirmed yet. Open the link in the email first. If you were '
        'also emailed at your current address, open that link too.',
  }) async {
    final auth = Supabase.instance.client.auth;
    final User? user;
    try {
      // Ask the server directly: the link may have been opened in a browser
      // or on another device, which this app's session doesn't see.
      user = (await auth.getUser().timeout(_authTimeout)).user;
    } on TimeoutException {
      return (text: _timeoutMessage, isError: true);
    } on AuthException catch (error) {
      debugPrint('Checking email change failed: $error');
      return (text: userFacingError(error), isError: true);
    }
    _reload();
    if (user?.email?.toLowerCase() != pendingEmail.toLowerCase()) {
      return (text: stillPending, isError: false);
    }
    // Refresh the session so its token carries the new email too. Not
    // awaited: the change is already confirmed, and refreshing can be slow.
    unawaited(
      auth.refreshSession().then<void>(
        (_) {},
        onError: (Object error) =>
            debugPrint('Session refresh after email change failed: $error'),
      ),
    );
    if (mounted) _showInfo('Email updated to $pendingEmail.');
    return null;
  }

  Future<void> _setDismissedEmailChange(String? email) async {
    if (mounted) setState(() => _dismissedEmailChange = email);
    try {
      final preferences = await SharedPreferences.getInstance();
      email == null
          ? await preferences.remove(_dismissedEmailChangeKey)
          : await preferences.setString(_dismissedEmailChangeKey, email);
    } catch (error) {
      debugPrint('Could not save dismissed email change: $error');
    }
  }

  void _keepCurrentEmail(Profile profile, String pendingEmail) {
    _setDismissedEmailChange(pendingEmail);
    _showInfo(
      profile.email == null
          ? 'Kept your current email.'
          : 'Kept ${profile.email} as your email.',
    );
  }

  Future<String?> _resendEmailChange(String pendingEmail) async {
    try {
      await Supabase.instance.client.auth
          .resend(
            type: OtpType.emailChange,
            email: pendingEmail,
            emailRedirectTo: authRedirectUrl,
          )
          .timeout(_authTimeout);
      return null;
    } on TimeoutException {
      return _timeoutMessage;
    } on AuthException catch (error) {
      debugPrint('Resending email change failed: $error');
      return userFacingError(error);
    }
  }

  // ------------------------------------------------------------------ layout

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppbar(
        title: 'Account details',
        useLiquidGlassBackButton: false,
      ),
      body: FutureBuilder<Profile?>(
        future: _profile,
        builder: (context, snapshot) {
          // Reloads keep the old profile on screen instead of flashing a
          // spinner; only the first load shows one.
          final Widget child;
          if (snapshot.hasError && !snapshot.hasData) {
            child = Center(
              key: const ValueKey('error'),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  userFacingError(snapshot.error),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          } else if (!snapshot.hasData) {
            child = snapshot.connectionState == ConnectionState.done
                ? const Center(
                    key: ValueKey('missing'),
                    child: Text('Profile not found.'),
                  )
                : const Center(
                    key: ValueKey('loading'),
                    child: CircularProgressIndicator(),
                  );
          } else {
            child = _buildDetails(context, snapshot.data!);
          }

          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: child,
          );
        },
      ),
    );
  }

  Widget _buildDetails(BuildContext context, Profile profile) {
    final pendingEmail = profile.pendingEmail == _dismissedEmailChange
        ? null
        : profile.pendingEmail;
    return ListView(
      key: const ValueKey('details'),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        const SizedBox(height: 16),
        Center(
          child: Semantics(
            button: true,
            label: 'Change profile icon',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _isSavingAvatar ? null : () => _editAvatar(profile),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: ProfileAvatar(
                      key: ValueKey(profile.avatar),
                      username: profile.username,
                      avatar: profile.avatar,
                      radius: 48,
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _isSavingAvatar
                        ? const SizedBox.square(
                            dimension: 96,
                            child: CircularProgressIndicator(),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      child: AppIcon(
                        Icons.edit,
                        size: 16,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        GlassLens(
          style: glassCardStyleFor(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: Column(
              children: [
                EditableDetailTile(
                  label: 'Username',
                  value: profile.username,
                  icon: Icons.person_outline,
                  autofillHints: const [AutofillHints.username],
                  onSave: (value) => _saveUsername(profile, value),
                ),
                const Divider(height: 1),
                EditableDetailTile(
                  label: 'Email',
                  value: profile.email,
                  icon: Icons.email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  helperText:
                      'We will email a confirmation link to the new address.',
                  onSave: (value) => _saveEmail(profile, value),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    child: pendingEmail == null
                        ? const SizedBox(width: double.infinity)
                        : EmailVerificationPanel(
                            key: ValueKey(pendingEmail),
                            pendingEmail: pendingEmail,
                            onCheck: () => _checkEmailChange(pendingEmail),
                            onResend: () => _resendEmailChange(pendingEmail),
                            onDismiss: () =>
                                _keepCurrentEmail(profile, pendingEmail),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 16),
        GlassButton(
          height: 64,
          style: glassButtonStyle,
          onPressed: _signOut,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const AppIcon(Icons.logout, color: Colors.redAccent),
              title: const Text(
                'Sign out',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ),
        ),
        SizedBox(height: 12),
        GlassButton(
          height: 64,
          style: glassButtonStyle,
          onPressed: _isDeletingAccount ? null : _confirmDeleteAccount,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const AppIcon(
                Icons.delete_forever_outlined,
                color: Colors.redAccent,
              ),
              title: const Text(
                'Delete account',
                style: TextStyle(color: Colors.redAccent),
              ),
              trailing: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _isDeletingAccount
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (error) {
      debugPrint('Sign out failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userFacingError(error))));
    }
  }

  // error handling for account deletion
  String _deleteAccountFailureMessage(FunctionException error) {
    final details = error.details;
    final code = details is Map ? details['code'] : null;

    if (error.status == 0) {
      return 'Could not reach the account deletion service. Check your '
          'connection and try again.';
    }
    if (error.status == 404) {
      return 'The account deletion service is not deployed. Deploy the '
          'delete-account Edge Function and try again.';
    }
    if (error.status == 401) {
      return 'Your session expired. Sign in again and retry.';
    }
    if (code == 'function_not_configured') {
      return 'The account deletion service is missing its Supabase keys. '
          'Check the Edge Function configuration.';
    }
    if (code == 'delete_rejected' || error.status >= 500) {
      return 'Supabase could not delete the account. A related table may be '
          'blocking deletion; check the Edge Function logs and delete rules.';
    }

    return 'Could not delete the account (HTTP ${error.status}). Check the '
        'Supabase Edge Function logs.';
  }

  void _showAccountMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Theme.of(context).colorScheme.surface,
          elevation: 8,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          content: Row(
            children: [
              const AppIcon(Icons.error_outline, color: Colors.redAccent),
              const SizedBox(width: 12),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(dialogContext).colorScheme.surface,
        surfaceTintColor: Theme.of(dialogContext).colorScheme.surface,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(
            color: Theme.of(dialogContext).colorScheme.outlineVariant,
          ),
        ),
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your account and its associated data. '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingAccount = true);
    try {
      await Supabase.instance.client.functions.invoke('delete-account');
    } on FunctionException catch (error) {
      debugPrint('Account deletion failed: $error');
      if (!mounted) return;
      _showAccountMessage(_deleteAccountFailureMessage(error));
      return;
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }

    try {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    } on AuthException catch (error) {
      debugPrint('Could not clear the deleted account session: $error');
      if (!mounted) return;
      _showAccountMessage(
        'Account deleted. Restart the app to finish signing out.',
      );
      return;
    }

    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
