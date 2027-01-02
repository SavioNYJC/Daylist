import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

/// Where links in Supabase auth emails send the user back to. Both must be
/// listed in the Supabase project's allowed redirect URLs.
String get authRedirectUrl =>
    kIsWeb ? Uri.base.origin : 'daylist://login-callback';

/// Whether [error] only means the user backed out of Google's sign-in page.
/// Expired email links are "access_denied" too, but carry an error code
/// (which Supabase stores in statusCode).
bool isCancelledSignIn(AuthException error) =>
    error.code == 'access_denied' && error.statusCode == null;
