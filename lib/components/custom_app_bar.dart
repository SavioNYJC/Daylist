import 'package:daylist/components/glass.dart';
import 'package:daylist/utils/appearance_preferences.dart';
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
    this.noBackButton = false,
    this.bigTitle = false,
    this.section,
  });

  final String title;
  final bool useLiquidGlassBackButton;
  final String? subtitle;

  /// Optional line(s) shown below the title, e.g. a blend's description.
  final String? caption;
  final Widget? action;

  /// Slightly see-through bar for pages whose content scrolls underneath it
  /// (with `Scaffold.extendBodyBehindAppBar`).
  final bool translucent;
  final bool noBackButton;
  final bool bigTitle;
  final String? section;

  @override
  Size get preferredSize => const Size.fromHeight(215);

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    // No backdrop blur: blurring every frame made scrolling and page
    // transitions stutter. A mostly-opaque tint keeps the text readable.
    final alpha = translucent ? 0.8 : 1.0;
    const radius = BorderRadius.vertical(bottom: Radius.circular(40));
    final isPermanentBlueHeader =
        section == AppearanceSections.myPlaylists ||
        section == AppearanceSections.blends ||
        section == AppearanceSections.todaysBlend ||
        section == AppearanceSections.blendEvent;
    final isPlaylistHeader = isPermanentBlueHeader;
    final isBlendsHeader =
        section == AppearanceSections.blends ||
        section == AppearanceSections.todaysBlend ||
        section == AppearanceSections.blendEvent;
    final bar = SizedBox(
      height: preferredSize.height,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isPlaylistHeader)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF172A54),
                      Color(0xFF405B86),
                      Color(0xFF7B91C7),
                    ],
                  ),
                ),
              )
            else
              DecoratedBox(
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
                ),
              ),
            if (isPlaylistHeader) ...[
              if (!isBlendsHeader)
                const Positioned(
                  right: 28,
                  top: 18,
                  child: Icon(
                    Icons.play_arrow_outlined,
                    size: 72,
                    color: Color(0xAA7CC8ED),
                  ),
                )
              else
                const Positioned(
                  right: 92,
                  top: 18,
                  child: Icon(Icons.link, size: 64, color: Color(0xAA92B8E8)),
                ),
              const Positioned(
                right: 82,
                bottom: 18,
                child: Icon(
                  Icons.music_note,
                  size: 58,
                  color: Color(0xAAF09AB3),
                ),
              ),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 50),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      noBackButton
                          ? SizedBox(height: 30)
                          : useLiquidGlassBackButton
                          ? GlassLens(child: _buildBackButton(context))
                          : _buildBackButton(context),
                      const Spacer(),
                      ?action,
                    ],
                  ),
                ),
                if (action == null) SizedBox(height: 14),
                const SizedBox(height: 20),
                Expanded(
                  // The bar's height is fixed (pages lay out around it), so with
                  // large system text the text block shrinks to fit instead of
                  // overflowing. It keeps the full width, so titles still wrap.
                  child: LayoutBuilder(
                    builder: (context, constraints) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: _buildTextBlock(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return bar;
  }

  Widget _buildTextBlock(BuildContext context) {
    final isPlaylistHeader =
        section == AppearanceSections.myPlaylists ||
        section == AppearanceSections.blends ||
        section == AppearanceSections.todaysBlend ||
        section == AppearanceSections.blendEvent;
    final titleColor = isPlaylistHeader ? Colors.white : null;
    final captionColor = isPlaylistHeader
        ? const Color(0xDDFFFFFF)
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The slot above the title is only reserved when it's used or
        // there's no caption, so a caption gets room for two lines.
        if (subtitle != null || caption == null)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 28),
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
            style:
                (bigTitle
                        ? Theme.of(context).textTheme.headlineLarge
                        : Theme.of(context).textTheme.headlineMedium)
                    ?.copyWith(color: titleColor),
            softWrap: true,
          ),
        ),
        if (caption case final caption?)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 4, 32, 0),
            child: Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: captionColor),
            ),
          ),
      ],
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return IconButton(
      onPressed: () => Navigator.of(context).maybePop(),
      icon: AppIcon(Icons.chevron_left, size: 30),
    );
  }
}
