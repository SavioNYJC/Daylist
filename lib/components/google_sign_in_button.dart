import 'package:daylist/utils/auth_redirect.dart';
import 'package:daylist/utils/themes.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Opens Google's sign-in page in the browser. It returns through
/// [authRedirectUrl], and the auth listener in main then shows home. New users
/// get an account; an existing account with the same email is reused.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({super.key, this.signIn});

  /// Replaces opening the browser in tests. Returns whether it opened.
  final Future<bool> Function()? signIn;

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  bool _isOpening = false;
  String? _message;

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isOpening = true;
      _message = null;
    });
    String? message;
    try {
      final opened =
          await (widget.signIn?.call() ??
              Supabase.instance.client.auth.signInWithOAuth(
                OAuthProvider.google,
                redirectTo: authRedirectUrl,
                // The phone's browser, where people are often already signed
                // in to Google, and which closes itself on the way back.
                authScreenLaunchMode: LaunchMode.externalApplication,
              ));
      if (!opened) message = 'Could not open Google sign-in. Please try again.';
    } on AuthException catch (error) {
      debugPrint('Google sign-in failed: $error');
      message = userFacingError(error);
    } catch (error) {
      debugPrint('Google sign-in failed: $error');
      message = 'Could not open Google sign-in. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _isOpening = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    // White with dark text in both themes, as Google's branding rules ask.
    const foreground = Color(0xFF1F1F1F);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(
          onPressed: _isOpening ? null : _signIn,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: foreground,
            disabledBackgroundColor: Colors.white,
            disabledForegroundColor: foreground,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            textStyle: Theme.of(context).textTheme.titleMedium,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/google_g.png',
                width: 22,
                height: 22,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 12),
              const Flexible(child: Text('Continue with Google')),
            ],
          ),
        ),
        if (_message case final message?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: AppFontSize.body,
              ),
            ),
          ),
      ],
    );
  }
}

/// Separates Google sign-in from the email form on the auth pages.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    const line = Expanded(child: Divider(color: Colors.white54));
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 20),
      child: Row(
        children: [
          line,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('or', style: TextStyle(color: Colors.white)),
          ),
          line,
        ],
      ),
    );
  }
}
