import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';

class CustomAppbar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppbar({
    super.key,
    required this.title,
    this.useLiquidGlassBackButton = true,
    this.subtitle,
  });

  final String title;
  final bool useLiquidGlassBackButton;
  final String? subtitle;

  @override
  Size get preferredSize => const Size.fromHeight(220);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: preferredSize.height,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF38415C), Color(0xFFD1DBFA)],
            stops: [0, 0.5],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 50),
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: useLiquidGlassBackButton
                  ? LiquidGlassLens(child: _buildBackButton(context))
                  : _buildBackButton(context),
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
      onPressed: () => Navigator.of(context).pop(),
      icon: const Icon(Icons.chevron_left, color: Colors.black, size: 30),
    );
  }
}
