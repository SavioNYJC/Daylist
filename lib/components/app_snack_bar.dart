import 'package:daylist/components/app_icon.dart';
import 'package:material_ui/material_ui.dart';

/// The app's notification: a floating rounded card in the same colours as
/// the glass cards, with an optional Undo.
///
/// Returns the controller so callers can act when it closes, e.g. only
/// delete for real once the Undo window has passed.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showAppSnackBar(
  BuildContext context,
  String message, {
  IconData? icon,
  VoidCallback? onUndo,
  // For sheets that show messages on their own messenger, above the sheet.
  ScaffoldMessengerState? messenger,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final isDark = theme.brightness == Brightness.dark;
  final target = (messenger ?? ScaffoldMessenger.of(context))
    ..hideCurrentSnackBar();
  return target.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
      elevation: 6,
      backgroundColor: isDark
          ? const Color(0xF2202027)
          : const Color(0xF7FFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.outlineVariant),
      ),
      duration: Duration(seconds: onUndo == null ? 3 : 5),
      // An action normally keeps the snackbar up until tapped; this one
      // should time out like the rest.
      persist: false,
      content: Row(
        children: [
          if (icon != null) ...[
            AppIcon(icon, size: 22, color: colors.primary),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      action: onUndo == null
          ? null
          : SnackBarAction(
              label: 'Undo',
              textColor: colors.primary,
              onPressed: onUndo,
            ),
    ),
  );
}
