import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

class CustomAppbar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppbar({
    super.key,
    required this.title,
    this.useLiquidGlassBackButton = true,
    this.subtitle,
    this.action,
  });

  final String title;
  final bool useLiquidGlassBackButton;
  final String? subtitle;
  final Widget? action;

  @override
  Size get preferredSize => const Size.fromHeight(220);

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: preferredSize.height,
      child: DecoratedBox(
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 50),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  useLiquidGlassBackButton
                      ? LiquidGlassLens(child: _buildBackButton(context))
                      : _buildBackButton(context),
                  const Spacer(),
                  ?action,
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 28,
              child: subtitle == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodyMedium!
                            .apply(fontWeightDelta: 1),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineLarge,
                softWrap: true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      onPressed: () => Navigator.of(context).maybePop(),
      icon: Icon(
        Icons.chevron_left,
        color: Theme.of(context).colorScheme.onSurface,
        size: 30,
      ),
    );
  }
}
