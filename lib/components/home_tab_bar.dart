import 'package:daylist/components/glass.dart';
import 'package:daylist/utils/themes.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

/// One destination in [HomeTabBar].
class HomeTab {
  const HomeTab({
    required this.key,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.wrapButton,
  });

  final Key key;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function(Widget child)? wrapButton;
}

/// Floating glass bar along the bottom of the home screen that switches
/// between its tabs.
class HomeTabBar extends StatelessWidget {
  const HomeTabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const double barHeight = 68;
  static const double _gapBelow = 12;

  /// Space the bar covers at the bottom of the screen, so content scrolling
  /// underneath can stop above it.
  static double occupiedHeight(BuildContext context) =>
      barHeight + _gapBelow + MediaQuery.viewPaddingOf(context).bottom;

  final List<HomeTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        _gapBelow + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: SizedBox(
        height: barHeight,
        child: GlassLens(
          style: glassCardStyleFor(context).copyWith(
            shape: LiquidGlassShape.roundedRectangle(
              cornerRadius: barHeight / 2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(child: _buildTabButton(i)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton(int index) {
    final tab = tabs[index];
    final button = _HomeTabButton(
      tab: tab,
      selected: index == selectedIndex,
      onTap: () => onSelected(index),
    );
    return tab.wrapButton?.call(button) ?? button;
  }
}

class _HomeTabButton extends StatelessWidget {
  const _HomeTabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final HomeTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected ? colors.primary : colors.onSurfaceVariant;
    const radius = BorderRadius.all(Radius.circular(28));

    return Semantics(
      key: tab.key,
      button: true,
      selected: selected,
      label: tab.label,
      // The InkWell's own tap is hidden by excludeSemantics, so screen
      // readers need this one to switch tabs.
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: radius,
              color: selected
                  ? colors.primary.withValues(alpha: 0.16)
                  : Colors.transparent,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? tab.selectedIcon : tab.icon,
                  color: foreground,
                  size: 24,
                ),
                const SizedBox(height: 2),
                // Large system text shrinks to fit the space left under the
                // icon, in height as well as width, instead of overflowing.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tab.label,
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: foreground,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
