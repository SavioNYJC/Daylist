import 'package:daylist/screens/help_page.dart' show privacyPolicyUrl;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Tells people what happens to their data where it's collected; no checkbox,
/// as nothing here is optional.
class PrivacyNote extends StatelessWidget {
  const PrivacyNote({super.key, required this.action});

  /// What agrees to the policy, e.g. "creating an account".
  final String action;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => launchUrl(
        privacyPolicyUrl,
        mode: LaunchMode.externalApplication,
      ).catchError((Object _) => false),
      child: Text.rich(
        TextSpan(
          text: 'By $action, you agree to our ',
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
        style: Theme.of(context).textTheme.bodySmall!
            .apply(color: Colors.white),
      ),
    );
  }
}
