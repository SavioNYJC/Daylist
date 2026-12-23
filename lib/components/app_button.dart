import 'package:daylist/utils/themes.dart';
import 'package:material_ui/material_ui.dart';

/// The app's full-width action button ("Create", "Log in", "Save"). Solid, so
/// its label is readable on any page in light and dark mode; [GlassButton] is
/// for controls floating over content.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.secondary = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Shows a spinner in place of the label and ignores taps.
  final bool busy;

  /// The quieter look, for the alternative to a page's main action.
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final background = secondary ? colors.secondaryContainer : colors.primary;
    final foreground = secondary
        ? colors.onSecondaryContainer
        : colors.onPrimary;
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        // Busy keeps its colour; only a truly unavailable action is greyed.
        disabledBackgroundColor: busy ? background : null,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        textStyle: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontSize: AppFontSize.large),
      ),
      child: busy
          ? SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
                semanticsLabel: label,
              ),
            )
          : Text(label),
    );
  }
}
