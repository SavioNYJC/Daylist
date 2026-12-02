import 'package:daylist/components/customappbar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/user_facing_error.dart';

class Profile {
  const Profile({required this.userId, this.username});

  final String userId;
  final String? username;

  factory Profile.fromMap(Map<String, dynamic> row) {
    return Profile(
      userId: row['user_id'] as String,
      username: row['username'] as String?,
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.profileLoader});

  final Future<Profile?> Function()? profileLoader;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Future<Profile?> _profile = _loadProfile();
  bool _isDeletingAccount = false;

  Future<Profile?> _loadProfile() async {
    if (widget.profileLoader case final loader?) return loader();

    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      throw StateError('You must be signed in to view your profile');
    }

    final row = await client
        .from('profiles')
        .select('user_id, username')
        .eq('user_id', user.id)
        .maybeSingle();

    return row == null ? null : Profile.fromMap(row);
  }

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
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  userFacingError(snapshot.error),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final profile = snapshot.data;
          if (profile == null) {
            return const Center(child: Text('Profile not found.'));
          }

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _ProfileDetailRow(
                label: 'Username',
                value: profile.username ?? 'Not set',
              ),
              const Divider(height: 1),
              _ProfileDetailRow(label: 'User ID', value: profile.userId),

              // edit profile details
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Update account details'),
                onTap: () => _editAccountDetails(profile),
              ),

              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text(
                  'Sign out',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: _signOut,
              ),

              // delete account
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.delete_forever_outlined,
                  color: Colors.redAccent,
                ),
                title: const Text(
                  'Delete account',
                  style: TextStyle(color: Colors.redAccent),
                ),
                trailing: _isDeletingAccount
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
                onTap: _isDeletingAccount ? null : _confirmDeleteAccount,
              ),
              const Divider(height: 1),
            ],
          );
        },
      ),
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

  // editing account details
  Future<void> _editAccountDetails(Profile profile) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateAccountDetailsDialog(
        profile: profile,
        onSaved: () {
          if (!mounted) return;
          setState(() => _profile = _loadProfile());
        },
      ),
    );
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
              const Icon(Icons.error_outline, color: Colors.redAccent),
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

class _ProfileDetailRow extends StatelessWidget {
  const _ProfileDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}

class _UpdateAccountDetailsDialog extends StatefulWidget {
  const _UpdateAccountDetailsDialog({
    required this.profile,
    required this.onSaved,
  });

  final Profile profile;
  final VoidCallback onSaved;

  @override
  State<_UpdateAccountDetailsDialog> createState() =>
      _UpdateAccountDetailsDialogState();
}

class _UpdateAccountDetailsDialogState
    extends State<_UpdateAccountDetailsDialog> {
  late final TextEditingController _usernameController = TextEditingController(
    text: widget.profile.username ?? '',
  );
  String? _errorMessage;
  bool _isSaving = false;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _saveUsername() async {
    if (_isSaving) return;
    final username = _usernameController.text.trim();
    if (username.isEmpty) {
      setState(() => _errorMessage = 'Please enter a username.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final client = Supabase.instance.client;
      final usernameChanged =
          username.toLowerCase() !=
          (widget.profile.username ?? '').trim().toLowerCase();
      if (usernameChanged) {
        final isAvailable = await client.rpc(
          'is_username_available',
          params: {'candidate_username': username},
        );
        if (!mounted) return;
        if (isAvailable != true) {
          setState(() {
            _isSaving = false;
            _errorMessage =
                'That username is already taken. Please choose another.';
          });
          return;
        }

        final updatedProfile = await client
            .from('profiles')
            .update({'username': username})
            .eq('user_id', widget.profile.userId)
            .select('user_id')
            .maybeSingle();
        if (!mounted) return;
        if (updatedProfile == null) {
          setState(() {
            _isSaving = false;
            _errorMessage =
                'Could not save your username. Please try again or '
                'contact support.';
          });
          return;
        }
      }

      if (!mounted) return;
      widget.onSaved();
      Navigator.of(context).pop();
    } on PostgrestException catch (error) {
      debugPrint('Account details update failed: $error');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = userFacingError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      surfaceTintColor: Theme.of(context).colorScheme.surface,
      title: const Text('Update account details'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _usernameController,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _saveUsername(),
            decoration: const InputDecoration(labelText: 'Username'),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _isSaving ? null : _saveUsername,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
