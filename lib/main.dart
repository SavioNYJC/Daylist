import 'package:daylist/transitions/route_transition_observer.dart';

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:daylist/screens/home_page.dart';
import 'package:daylist/screens/reset_password_page.dart';
import 'package:daylist/screens/welcome_page.dart';
import 'package:daylist/utils/app_theme_mode.dart';
import 'package:daylist/utils/themes.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/login_page.dart';
import 'utils/user_facing_error.dart';

final ValueNotifier<bool> _emailConfirmationReceived = ValueNotifier(false);
final ValueNotifier<bool> _passwordRecoveryReceived = ValueNotifier(false);
final ValueNotifier<String?> _authCallbackError = ValueNotifier(null);
final Set<String> _handledAuthCallbackUris = {};
final GlobalKey<NavigatorState> _appNavigatorKey = GlobalKey<NavigatorState>();

ResetPasswordPage _resetPasswordPage() => ResetPasswordPage(
  onBackToLogin: () {
    _passwordRecoveryReceived.value = false;
    _appNavigatorKey.currentState?.pushAndRemoveUntil(
      CupertinoPageRoute<void>(builder: (_) => const LoginPage()),
      (_) => false,
    );
  },
);

void _navigateToPasswordRecoveryPage() {
  final navigator = _appNavigatorKey.currentState;
  if (navigator == null) return;

  navigator.pushAndRemoveUntil(
    CupertinoPageRoute<void>(builder: (_) => _resetPasswordPage()),
    (_) => false,
  );
}

bool _isAuthCallbackLink(Uri uri) {
  final fragmentParameters = Uri.splitQueryString(uri.fragment);
  const callbackParameters = [
    'access_token',
    'code',
    'error',
    'error_code',
    'error_description',
  ];
  return callbackParameters.any(
    (parameter) =>
        uri.queryParameters.containsKey(parameter) ||
        fragmentParameters.containsKey(parameter),
  );
}

Future<void> _handleAuthCallbackLink(Uri uri) async {
  try {
    final isAuthCallback = _isAuthCallbackLink(uri);
    if (!isAuthCallback || !_handledAuthCallbackUris.add(uri.toString())) {
      return;
    }

    // Signup confirmations arrive signed out; a signed-in user following a
    // link is confirming an email change, which the account page handles.
    final wasSignedIn = Supabase.instance.client.auth.currentSession != null;
    final response = await Supabase.instance.client.auth.getSessionFromUrl(uri);
    final fragmentParameters = Uri.splitQueryString(uri.fragment);
    final isPasswordRecovery =
        response.redirectType == AuthChangeEvent.passwordRecovery.name ||
        response.redirectType == 'recovery' ||
        uri.queryParameters['type'] == 'recovery' ||
        fragmentParameters['type'] == 'recovery';

    if (isPasswordRecovery) {
      _emailConfirmationReceived.value = false;
      _passwordRecoveryReceived.value = true;
      _navigateToPasswordRecoveryPage();
    } else {
      _passwordRecoveryReceived.value = false;
      // The link normally signs the new user straight in, and the auth
      // listener in main() then shows the home page. The "confirmed, now log
      // in" page is only for when no session came back.
      _emailConfirmationReceived.value =
          !wasSignedIn && Supabase.instance.client.auth.currentSession == null;
    }
    _authCallbackError.value = null;
  } on AuthException catch (error) {
    debugPrint('Could not complete the authentication link: $error');
    // Signed-in users (email change) keep their screen; the account page
    // re-checks with the server instead.
    if (Supabase.instance.client.auth.currentSession != null) return;
    _authCallbackError.value = userFacingError(error);
  } on FormatException catch (error) {
    debugPrint('Could not parse the authentication link: $error');
    _authCallbackError.value =
        'This link is invalid. Request a new password reset link.';
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://owhfuqhpuoluyapbuhge.supabase.co',
    publishableKey: 'sb_publishable_GXA7TxGejB3-uTXAI00gbQ_PVVXVrKl',
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );

  if (kIsWeb) {
    await _handleAuthCallbackLink(Uri.base);
  } else {
    final appLinks = AppLinks();
    appLinks.uriLinkStream.listen(
      (uri) => unawaited(_handleAuthCallbackLink(uri)),
      onError: (Object error) {
        debugPrint('Could not read the authentication link: $error');
      },
    );
    final initialLink = await appLinks.getInitialLink();
    if (initialLink != null) {
      await _handleAuthCallbackLink(initialLink);
    }
  }

  // Signing in or out swaps the root page between welcome and home. Close
  // whatever was stacked on top (sign-up, login, settings…) so it can't
  // reappear afterwards.
  final auth = Supabase.instance.client.auth;
  var hadSession = auth.currentSession != null;
  auth.onAuthStateChange.listen((state) {
    final hasSession = state.session != null;
    if (hasSession != hadSession) {
      _appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    if (hasSession && !hadSession) {
      // These replace the root page; signed in, it should be home.
      _authCallbackError.value = null;
      _emailConfirmationReceived.value = false;
    }
    hadSession = hasSession;
  });

  await loadAppThemePreference();
  runApp(const MyApp());
}

final _routeTransitionObserver = RouteTransitionObserver();

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daylist',
      navigatorKey: _appNavigatorKey,
      navigatorObservers: [_routeTransitionObserver],
      // Android's stretch overscroll moves scrolling content into its own
      // layer, where glass can't see behind it and renders black.
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        overscroll: false,
      ),
      theme: appTheme,
      builder: (context, child) => ValueListenableBuilder<bool>(
        valueListenable: isDarkModeEnabled,
        builder: (context, isDarkMode, _) =>
            Theme(data: isDarkMode ? darkAppTheme : appTheme, child: child!),
      ),
      home:
          home ??
          ValueListenableBuilder<bool>(
            valueListenable: _passwordRecoveryReceived,
            builder: (context, passwordRecovery, _) {
              if (passwordRecovery) {
                return _resetPasswordPage();
              }

              return ValueListenableBuilder<String?>(
                valueListenable: _authCallbackError,
                builder: (context, callbackError, _) {
                  if (callbackError != null) {
                    return LoginPage(notice: callbackError);
                  }

                  return ValueListenableBuilder<bool>(
                    valueListenable: _emailConfirmationReceived,
                    builder: (context, emailConfirmed, _) {
                      if (!emailConfirmed) {
                        return const AuthGate();
                      }

                      return EmailConfirmedPage(
                        onLogIn: () {
                          Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) => const LoginPage(),
                            ),
                          );
                          _emailConfirmationReceived.value = false;
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
    );
  }
}

class EmailConfirmedPage extends StatelessWidget {
  const EmailConfirmedPage({super.key, required this.onLogIn});

  final VoidCallback onLogIn;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Email confirmed'),
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Your email has been confirmed. Log in to continue.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: onLogIn, child: const Text('Log in')),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;

    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Authentication issue')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      userFacingError(snapshot.error),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const LoginPage(),
                          ),
                        );
                      },
                      child: const Text('Log in'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final session = snapshot.data?.session ?? auth.currentSession;
        if (session != null) {
          return HomePage(userId: session.user.id);
        }

        return WelcomePage();
      },
    );
  }
}
