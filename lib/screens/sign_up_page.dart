import 'package:daylist/components/glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/utils/auth_redirect.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/utils/themes.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'help_page.dart' show privacyPolicyUrl;
import 'login_page.dart';
import '../utils/user_facing_error.dart';

import 'package:daylist/components/app_icon.dart';

class SignUpPage extends StatefulWidget {
  final String suppliedEmail;

  const SignUpPage({super.key, this.suppliedEmail = ""});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _username = TextEditingController();
  String? _message;

  @override
  void initState() {
    super.initState();
    _email.text = widget.suppliedEmail;
  }

  Future<void> _signUp() async {
    FocusScope.of(context).unfocus();
    final username = _username.text.trim();
    if (username.isEmpty) {
      setState(() => _message = 'Please enter a username.');
      return;
    }
    if (_password.text != _confirmPassword.text) {
      setState(() => _message = 'The passwords do not match.');
      return;
    }

    try {
      final isUsernameAvailable = await Supabase.instance.client.rpc(
        'is_username_available',
        params: {'candidate_username': username},
      );

      if (!mounted) return;
      if (isUsernameAvailable != true) {
        setState(
          () => _message =
              'That username is already taken. Please choose another.',
        );
        return;
      }

      final response = await Supabase.instance.client.auth.signUp(
        email: _email.text.trim(),
        password: _password.text,
        emailRedirectTo: authRedirectUrl,
        data: {'username': username},
      );

      if (!mounted) return;
      if (response.session == null) {
        // Replace, so going back from login can't reopen the filled-in form.
        Navigator.of(context).pushReplacement(
          CupertinoPageRoute<void>(
            builder: (_) => LoginPage(
              notice:
                  'We sent a confirmation email to ${_email.text.trim()}. '
                  'Confirm your email, then log in.',
            ),
          ),
        );
        return;
      }

      setState(() => _message = 'Account created and signed in.');
    } on AuthException catch (error) {
      debugPrint('Sign up failed: $error');
      if (!mounted) return;
      setState(() => _message = userFacingError(error));
    } on PostgrestException catch (error) {
      debugPrint('Sign up profile creation failed: $error');
      if (!mounted) return;
      setState(() => _message = userFacingError(error));
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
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
          stops: [0.3, 0.6, 1.0],
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: IconButton(
            onPressed: () {
              var navigator = Navigator.of(context);
              navigator.pop();
            },
            icon: AppIcon(Icons.chevron_left, size: 30),
          ),
        ),
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 20),
                  Text(
                    "Sign up",
                    style: TextStyle(
                      fontSize: AppFontSize.display,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.left,
                  ),
                  SizedBox(height: 40),
                  TextField(
                    style: TextStyle(color: Colors.white),
                    controller: _username,
                    decoration: const InputDecoration(
                      hintText: 'Enter username',
                      hintStyle: TextStyle(color: Colors.white),
                    ),
                  ),
                  SizedBox(height: 20),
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
                  SizedBox(height: 20),
                  TextField(
                    style: TextStyle(color: Colors.white),

                    controller: _confirmPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                      hintText: 'Re-enter password',
                      hintStyle: TextStyle(color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 24),
                  GlassButton(
                    onPressed: _signUp,
                    child: Text(
                      'Create account',
                      style: Theme.of(context).textTheme.titleMedium!
                          .apply(color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Tells people what happens to their data where it's
                  // collected; no checkbox, as nothing here is optional.
                  TextButton(
                    onPressed: () => launchUrl(
                      privacyPolicyUrl,
                      mode: LaunchMode.externalApplication,
                    ).catchError((Object _) => false),
                    child: Text.rich(
                      TextSpan(
                        text: 'By creating an account, you agree to our ',
                        children: const [
                          TextSpan(
                            text: 'Privacy Policy',
                            style: TextStyle(
                              decoration: TextDecoration.underline,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextSpan(text: '.'),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall!.apply(
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(height: 24),
                  Center(
                    child: Text(
                      "Already have an account?",
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                  SizedBox(height: 20),
                  GlassButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        CupertinoPageRoute(builder: (_) => const LoginPage()),
                      );
                    },
                    child: Text(
                      'Log in',
                      style: Theme.of(context).textTheme.titleMedium!
                          .apply(color: Colors.white),
                    ),
                  ),

                  if (_message != null) Text(_message!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
