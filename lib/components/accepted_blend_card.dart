import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/utils/themes.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';

/// One card per blend: both avatars + names on top, then each person's
/// upcoming event side by side. No fixed height, so it grows with the
/// system font size instead of clipping.
class AcceptedBlendCard extends StatelessWidget {
  const AcceptedBlendCard({
    super.key,
    required this.connection,
    required this.onTap,
  });

  final BlendConnection connection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDarkMode = theme.brightness == Brightness.dark;

    return LiquidGlassLens(
      style: isDarkMode ? opaqueCardStyleFor(context) : glassCardStyle,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _AvatarPair(connection: connection, surface: colors.surface),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'You + ${connection.otherUsername}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.large,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  AppIcon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _MemberPreview(
                        name: 'You',
                        event: connection.myPreviewEvent,
                      ),
                    ),
                    VerticalDivider(
                      width: 24,
                      thickness: 1,
                      color: colors.outlineVariant,
                    ),
                    Expanded(
                      child: _MemberPreview(
                        name: connection.otherUsername,
                        event: connection.otherPreviewEvent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarPair extends StatelessWidget {
  const _AvatarPair({required this.connection, required this.surface});

  final BlendConnection connection;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    const radius = 16.0;
    // Overlapping circles; the ring separates the two avatars.
    Widget ringed(Widget child) => CircleAvatar(
      radius: radius + 2,
      backgroundColor: surface,
      child: child,
    );
    return SizedBox(
      width: radius * 2 + 4 + radius * 1.4,
      height: radius * 2 + 4,
      child: Stack(
        children: [
          ringed(
            ProfileAvatar(
              username: 'You',
              avatar: connection.myAvatar,
              radius: radius,
            ),
          ),
          Positioned(
            left: radius * 1.4,
            child: ringed(
              ProfileAvatar(
                username: connection.otherUsername,
                avatar: connection.otherAvatar,
                radius: radius,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberPreview extends StatelessWidget {
  const _MemberPreview({required this.name, required this.event});

  final String name;
  final String? event;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppFontSize.small,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          event ?? 'Nothing scheduled',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppFontSize.body,
            fontWeight: event == null ? FontWeight.w400 : FontWeight.w600,
            fontStyle: event == null ? FontStyle.italic : FontStyle.normal,
            color: event == null ? colors.onSurfaceVariant : colors.onSurface,
          ),
        ),
      ],
    );
  }
}
