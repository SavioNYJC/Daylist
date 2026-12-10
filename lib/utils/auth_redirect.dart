import 'package:flutter/foundation.dart' show kIsWeb;

/// Where links in Supabase auth emails send the user back to. Both must be
/// listed in the Supabase project's allowed redirect URLs.
String get authRedirectUrl =>
    kIsWeb ? Uri.base.origin : 'daylist://login-callback';
