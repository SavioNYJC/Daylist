import 'dart:async';

import 'package:daylist/components/app_button.dart';
import 'package:daylist/services/username_service.dart';
import 'package:daylist/utils/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shows [child] once the signed-in user has a username. Email sign-up asks
/// for one on its form; Google sign-in can't, so it is asked for here.
class UsernameGate extends StatefulWidget {
  const UsernameGate({
    super.key,
    required this.signUpUsername,
    required this.load,
    required this.save,
    required this.onLogOut,
    required this.child,
  });

  /// Gate for [user]; keyed by account so switching accounts checks again.
  factory UsernameGate.forUser(User user, {required Widget child}) {
    final client = Supabase.instance.client;
    return UsernameGate(
      key: ValueKey(user.id),
      signUpUsername: user.userMetadata?['username'] as String?,
      load: () => loadUsername(client, user.id),
      save: (username) =>
          saveUsername(client: client, userId: user.id, username: username),
      onLogOut: () => client.auth.signOut(scope: SignOutScope.local),
      child: child,
    );
  }

  /// The username given at email sign-up; with one there is nothing to check.
  final String? signUpUsername;
  final Future<String?> Function() load;

  /// Returns what went wrong, or null once saved.
  final Future<String?> Function(String username) save;
  final Future<void> Function() onLogOut;
  final Widget child;

  @override
  State<UsernameGate> createState() => _UsernameGateState();
}

class _UsernameGateState extends State<UsernameGate> {
  /// Null while checking.
  bool? _hasUsername;

  @override
  void initState() {
    super.initState();
    if (widget.signUpUsername?.trim().isNotEmpty == true) {
      _hasUsername = true;
    } else {
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    var hasUsername = true;
    try {
      final username = await widget.load().timeout(const Duration(seconds: 8));
      hasUsername = username?.trim().isNotEmpty == true;
    } catch (error) {
      // Offline: let them in, and ask the next time the app opens.
      debugPrint('Checking for a username failed: $error');
    }
    if (mounted) setState(() => _hasUsername = hasUsername);
  }

  @override
  Widget build(BuildContext context) => switch (_hasUsername) {
    true => widget.child,
    false => ChooseUsernamePage(
      save: widget.save,
      onSaved: () => setState(() => _hasUsername = true),
      onLogOut: widget.onLogOut,
    ),
    null => const Scaffold(body: Center(child: CircularProgressIndicator())),
  };
}

class ChooseUsernamePage extends StatefulWidget {
  const ChooseUsernamePage({
    super.key,
    required this.save,
    required this.onSaved,
    required this.onLogOut,
  });

  final Future<String?> Function(String username) save;
  final VoidCallback onSaved;
  final Future<void> Function() onLogOut;

  @override
  State<ChooseUsernamePage> createState() => _ChooseUsernamePageState();
}

class _ChooseUsernamePageState extends State<ChooseUsernamePage> {
  final _username = TextEditingController();
  bool _isSaving = false;
  String? _message;

  Future<void> _save() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();
    final username = _username.text.trim();
    if (username.isEmpty) {
      setState(() => _message = 'Please enter a username.');
      return;
    }
    setState(() {
      _isSaving = true;
      _message = null;
    });
    final error = await widget.save(username);
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _message = error;
    });
    if (error == null) widget.onSaved();
  }

  Future<void> _logOut() async {
    try {
      await widget.onLogOut();
    } catch (error) {
      // The local session is already gone; only telling the server failed.
      debugPrint('Logging out failed: $error');
    }
  }

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: authGradientColors(context),
          stops: const [0.3, 0.6, 1.0],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 60),
                const Text(
                  'Choose a username',
                  style: TextStyle(
                    fontSize: AppFontSize.display,
                    height: 1.1,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Friends use it to find you and Blend their day with yours. '
                  'You can change it later in Settings.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: AppFontSize.large,
                  ),
                ),
                const SizedBox(height: 32),
                TextField(
                  style: const TextStyle(color: Colors.white),
                  controller: _username,
                  autocorrect: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    hintText: 'Enter username',
                    hintStyle: TextStyle(color: Colors.white),
                  ),
                ),
                if (_message case final message?) ...[
                  const SizedBox(height: 12),
                  Text(message, style: const TextStyle(color: Colors.white)),
                ],
                const SizedBox(height: 24),
                AppButton(label: 'Continue', busy: _isSaving, onPressed: _save),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _isSaving ? null : _logOut,
                  child: const Text(
                    'Use a different account',
                    style: TextStyle(
                      color: Colors.white,
                      decoration: TextDecoration.underline,
                      decorationColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
