import 'package:daylist/components/app_button.dart';
import 'package:daylist/components/google_sign_in_button.dart';
// import 'package:daylist/screens/reset_password_page.dart';
import 'package:daylist/utils/auth_redirect.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/utils/themes.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/user_facing_error.dart';

import 'package:daylist/components/app_icon.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.notice, this.onBack});

  final String? notice;

  /// Replaces going back when this is the app's first page.
  final VoidCallback? onBack;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _message;
  bool _isRequestingPasswordReset = false;

  @override
  void initState() {
    super.initState();
    _message = widget.notice;
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      // Signing in closes this page and shows home (auth listener in main).
    } on AuthException catch (error) {
      debugPrint('Login failed: $error');
      if (!mounted) return;
      setState(() => _message = userFacingError(error));
    }
  }

  Future<void> _requestPasswordReset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _message = 'Enter your email address.');
      return;
    }

    setState(() {
      _isRequestingPasswordReset = true;
      _message = null;
    });

    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: authRedirectUrl,
      );
      if (!mounted) return;
      setState(() {
        _message =
            'If an account exists for that email, a reset link has been sent.';
      });
    } on AuthException catch (error) {
      debugPrint('Password reset request failed: $error');
      if (!mounted) return;
      setState(() => _message = userFacingError(error));
    } finally {
      if (mounted) {
        setState(() => _isRequestingPasswordReset = false);
      }
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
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
          stops: [0.3, 0.6, 1.0],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: IconButton(
            onPressed: widget.onBack ?? () => Navigator.of(context).pop(),
            icon: AppIcon(Icons.chevron_left, size: 30),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 20),
                Text(
                  "Log in",
                  style: TextStyle(
                    fontSize: AppFontSize.display,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.left,
                ),
                SizedBox(height: 40),
                const GoogleSignInButton(),
                const AuthDivider(),
                TextField(
                  style: TextStyle(color: Colors.white),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'Enter email',
                    hintStyle: TextStyle(color: Colors.white),
                  ),
                ),
                SizedBox(height: 20),
                TextField(
                  style: TextStyle(color: Colors.white),
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    hintText: 'Enter password',
                    hintStyle: TextStyle(color: Colors.white),
                  ),
                ),
                const SizedBox(height: 24),
                AppButton(label: 'Log in', onPressed: _login),

                SizedBox(height: 20),
                TextButton(
                  onPressed: _isRequestingPasswordReset
                      ? null
                      : _requestPasswordReset,
                  child: Text(
                    _isRequestingPasswordReset
                        ? "Sending reset link..."
                        : "Forgot password?",
                    style: Theme.of(context).textTheme.bodyMedium!.apply(
                      decoration: TextDecoration.underline,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (_message != null) SizedBox(height: 20),
                if (_message != null)
                  Text(
                    _message!,
                    style: Theme.of(context).textTheme.bodyMedium!
                        .apply(color: Colors.redAccent),
                  ),
                // SizedBox(height: 8),
                // TextButton(
                //   onPressed: () {
                //     var navigator = Navigator.of(context);
                //     navigator.push(
                //       CupertinoPageRoute(
                //         builder: (context) => ResetPasswordPage(
                //           onBackToLogin: () {
                //             navigator.pop(context);
                //           },
                //         ),
                //       ),
                //     );
                //   },
                //   child: Text("Test forgot password page"),
                // ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
