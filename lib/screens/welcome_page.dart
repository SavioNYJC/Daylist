import 'package:daylist/components/app_button.dart';
import 'package:daylist/components/google_sign_in_button.dart';
import 'package:daylist/components/privacy_note.dart';
import 'package:daylist/screens/login_page.dart';
import 'package:daylist/screens/sign_up_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/utils/themes.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _email = TextEditingController();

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
        resizeToAvoidBottomInset: true,
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            // keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                children: [
                  SizedBox(height: 60),
                  Text(
                    "Take control of your time.",
                    style: Theme.of(context).textTheme.headlineLarge!.apply(
                      color: Colors.white,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  SizedBox(height: 40),
                  Text(
                    "Organize your day into playlists, share schedules with others and live a more productive life.",
                    style: Theme.of(context).textTheme.bodyMedium!
                        .copyWith(fontSize: AppFontSize.title)
                        .apply(color: Colors.white),
                  ),
                  SizedBox(height: 40),
                  const GoogleSignInButton(),
                  const AuthDivider(),
                  TextField(
                    style: TextStyle(color: Colors.white),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: 'Enter email',
                      hintStyle: TextStyle(color: Colors.white),
                    ),
                  ),
                  SizedBox(height: 20),
                  AppButton(
                    label: 'Sign up with email',
                    onPressed: () {
                      var navigator = Navigator.of(context);
                      navigator.push(
                        CupertinoPageRoute(
                          builder: (context) {
                            return SignUpPage(suppliedEmail: _email.text);
                          },
                        ),
                      );
                    },
                  ),
                  SizedBox(height: 32),
                  Text(
                    "Already have an account?",
                    style: TextStyle(color: Colors.white),
                  ),
                  SizedBox(height: 20),
                  AppButton(
                    label: 'Log in',
                    secondary: true,
                    onPressed: () {
                      Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) => const LoginPage(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  const PrivacyNote(action: 'continuing'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
