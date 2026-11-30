import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

class CustomAppbar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppbar({
    super.key,
    required this.title,
    this.useLiquidGlassBackButton = true,
    this.subtitle,
    this.titleStyle,
  });

  final String title;
  final bool useLiquidGlassBackButton;
  final String? subtitle;
  final TextStyle? titleStyle;

  @override
  Size get preferredSize => const Size.fromHeight(180);

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDarkMode
              ? const [Color(0xFF171827), Color(0xFF242338)]
              : const [Color(0xFF38415C), Color(0xFFD1DBFA)],
          stops: [0, 0.5],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 24,
            top: 30,
            child: useLiquidGlassBackButton
                ? LiquidGlassLens(child: _buildBackButton(context))
                : _buildBackButton(context),
          ),
          if (subtitle != null)
            Positioned(
              left: 32,
              bottom: 72,
              child: Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodyMedium!
                    .apply(fontWeightDelta: 1),
              ),
            ),
          Positioned(
            left: 32,
            bottom: 22,
            child: Text(
              title,
              style: titleStyle ?? Theme.of(context).textTheme.headlineLarge,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      onPressed: () => Navigator.of(context).pop(),
      icon: Icon(
        Icons.chevron_left,
        color: Theme.of(context).colorScheme.onSurface,
        size: 30,
      ),
    );
  }
}
