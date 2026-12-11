import 'package:daylist/components/glass.dart';
import 'package:daylist/components/app_icon.dart';
import 'package:daylist/utils/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/user_facing_error.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, required this.onBackToLogin});

  final VoidCallback onBackToLogin;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  String? _message;
  bool _messageIsError = false;
  bool _isSaving = false;

  Future<void> _savePassword() async {
    FocusScope.of(context).unfocus();
    if (_newPassword.text.isEmpty) {
      setState(() {
        _message = 'Enter a new password.';
        _messageIsError = true;
      });
      return;
    }

    if (_newPassword.text != _confirmPassword.text) {
      setState(() {
        _message = 'Passwords do not match.';
        _messageIsError = true;
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _message = null;
    });

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _newPassword.text),
      );
      if (!mounted) return;
      setState(() {
        _message = 'Your password has been updated.';
        _messageIsError = false;
      });
    } on AuthException catch (error) {
      debugPrint('Password update failed: $error');
      if (!mounted) return;
      setState(() {
        _message = userFacingError(error);
        _messageIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  void dispose() {
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const fieldText = TextStyle(color: Colors.white);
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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'Back to login',
            onPressed: _isSaving ? null : widget.onBackToLogin,
            icon: AppIcon(Icons.chevron_left, size: 30),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                const Text(
                  'Reset password',
                  style: TextStyle(
                    fontSize: AppFontSize.display,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Choose a new password for your account.',
                  style: Theme.of(context).textTheme.bodyLarge!
                      .apply(color: Colors.white70),
                ),
                const SizedBox(height: 40),
                TextField(
                  controller: _newPassword,
                  obscureText: true,
                  style: fieldText,
                  decoration: const InputDecoration(
                    hintText: 'New password',
                    hintStyle: fieldText,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _confirmPassword,
                  obscureText: true,
                  style: fieldText,
                  onSubmitted: (_) => _isSaving ? null : _savePassword(),
                  decoration: const InputDecoration(
                    hintText: 'Confirm new password',
                    hintStyle: fieldText,
                  ),
                ),
                const SizedBox(height: 24),
                GlassButton(
                  onPressed: _isSaving ? null : _savePassword,
                  child: Text(_isSaving ? 'Saving...' : 'Save password'),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    _message!,
                    style: Theme.of(context).textTheme.bodyMedium!.apply(
                      color: _messageIsError
                          ? Colors.redAccent
                          : Colors.greenAccent,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                TextButton(
                  onPressed: _isSaving ? null : widget.onBackToLogin,
                  child: Text(
                    'Back to login',
                    style: Theme.of(context).textTheme.bodyMedium!.apply(
                      decoration: TextDecoration.underline,
                      color: Colors.white,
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
