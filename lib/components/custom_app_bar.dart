import 'dart:ui' show ImageFilter;

import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';

class CustomAppbar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppbar({
    super.key,
    required this.title,
    this.useLiquidGlassBackButton = true,
    this.subtitle,
    this.caption,
    this.action,
    this.translucent = false,
  });

  final String title;
  final bool useLiquidGlassBackButton;
  final String? subtitle;

  /// Optional line(s) shown below the title, e.g. a blend's description.
  final String? caption;
  final Widget? action;

  /// Frosted see-through bar for pages whose content scrolls underneath it
  /// (with `Scaffold.extendBodyBehindAppBar`).
  final bool translucent;

  @override
  Size get preferredSize => const Size.fromHeight(205);

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final alpha = translucent ? 0.72 : 1.0;
    const radius = BorderRadius.vertical(bottom: Radius.circular(40));
    final bar = SizedBox(
      height: preferredSize.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              for (final color
                  in isDarkMode
                      ? const [Color(0xFF171827), Color(0xFF242338)]
                      : const [Color(0xFF38415C), Color(0xFFD1DBFA)])
                color.withValues(alpha: alpha),
            ],
            stops: [0, 0.5],
          ),
          borderRadius: radius,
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
            // The slot above the title is only reserved when it's used or
            // there's no caption, so a caption gets room for two lines.
            if (subtitle != null || caption == null)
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
                style: Theme.of(context).textTheme.headlineMedium,
                softWrap: true,
              ),
            ),
            if (caption case final caption?)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 4, 32, 0),
                  child: Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (!translucent) return bar;
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: bar,
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      onPressed: () => Navigator.of(context).maybePop(),
      icon: AppIcon(Icons.chevron_left, size: 30),
    );
  }
}
