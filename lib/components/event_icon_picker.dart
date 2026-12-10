import 'package:daylist/components/app_icon.dart';
import 'package:daylist/utils/icons_list.dart';
import 'package:material_ui/material_ui.dart';

/// A square button showing [icon]; tapping it opens a grid of event icons
/// and reports the chosen one through [onChanged].
class EventIconPickerButton extends StatelessWidget {
  const EventIconPickerButton({
    super.key,
    required this.icon,
    required this.onChanged,
  });

  final IconData icon;
  final ValueChanged<IconData> onChanged;

  ButtonStyle _style(BuildContext context, double radius) =>
      IconButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        side: BorderSide(color: Theme.of(context).colorScheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      );

  Future<void> _pick(BuildContext context) async {
    final picked = await showModalBottomSheet<IconData>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      builder: (pickerContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GridView.count(
            crossAxisCount: 5,
            shrinkWrap: true,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (final option in availableEventIcons)
                IconButton(
                  tooltip: 'Select icon',
                  style: _style(pickerContext, 16),
                  onPressed: () => Navigator.of(pickerContext).pop(option),
                  icon: AppIcon(option),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 56,
      child: IconButton(
        tooltip: 'Choose event icon',
        style: _style(context, 20),
        onPressed: () => _pick(context),
        icon: AppIcon(icon),
      ),
    );
  }
}
