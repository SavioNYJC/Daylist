import 'package:daylist/utils/themes.dart';

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';

/// Columns to select from `profiles` to build an [AvatarInfo].
const avatarColumns = 'avatar_url, avatar_icon, avatar_color';

/// Icons a user can pick as their profile icon. Kept const so icon
/// tree-shaking still works when looking them up by stored codepoint.
const List<IconData> availableAvatarIcons = [
  Icons.person,
  Icons.face,
  Icons.sentiment_satisfied_alt,
  Icons.pets,
  Icons.cruelty_free,
  Icons.emoji_nature,
  Icons.local_florist,
  Icons.park,
  Icons.wb_sunny,
  Icons.nightlight_round,
  Icons.bolt,
  Icons.star,
  Icons.favorite,
  Icons.rocket_launch,
  Icons.sports_soccer,
  Icons.sports_basketball,
  Icons.music_note,
  Icons.headphones,
  Icons.palette,
  Icons.camera_alt,
  Icons.coffee,
  Icons.icecream,
  Icons.school,
  Icons.code,
];

const List<Color> availableAvatarColors = [
  Color(0xFF8476A7),
  Color(0xFF475FAB),
  Color(0xFF2E8B8B),
  Color(0xFF4C9A55),
  Color(0xFFE0A030),
  Color(0xFFE0703A),
  Color(0xFFD0506A),
  Color(0xFF6D6D6D),
];

class AvatarInfo {
  const AvatarInfo({this.photoUrl, this.iconCodepoint, this.colorValue});

  factory AvatarInfo.fromRow(Map<String, dynamic> row) => AvatarInfo(
    photoUrl: row['avatar_url'] as String?,
    iconCodepoint: (row['avatar_icon'] as num?)?.toInt(),
    colorValue: (row['avatar_color'] as num?)?.toInt(),
  );

  final String? photoUrl;
  final int? iconCodepoint;
  final int? colorValue;

  IconData? get icon {
    if (iconCodepoint == null) return null;
    for (final icon in availableAvatarIcons) {
      if (icon.codePoint == iconCodepoint) return icon;
    }
    return null;
  }

  Color? get color => colorValue == null ? null : Color(colorValue!);
}

/// Shows the user's photo, else their chosen icon, else their initial.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.username,
    this.avatar = const AvatarInfo(),
    this.radius = 20,
  });

  final String? username;
  final AvatarInfo avatar;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = username?.trim() ?? '';
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    final background = avatar.color ?? colors.surfaceContainerHighest;
    final foreground = avatar.color == null ? colors.primary : Colors.white;
    final icon = avatar.icon;
    final photoUrl = avatar.photoUrl;

    return Semantics(
      label: name.isEmpty ? 'Profile icon' : '$name profile icon',
      image: true,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: background,
        foregroundImage: photoUrl == null ? null : NetworkImage(photoUrl),
        // Shown while the photo loads, or if it fails.
        child: icon != null
            ? AppIcon(icon, color: foreground, size: radius * 1.1)
            : Text(
                initial,
                style: TextStyle(
                  color: foreground,
                  fontSize: radius * 0.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

/// What the user chose in [showAvatarEditor].
class AvatarEdit {
  const AvatarEdit({
    this.newPhotoBytes,
    this.newPhotoExtension = 'jpg',
    this.removePhoto = false,
    this.iconCodepoint,
    this.colorValue,
  });

  final Uint8List? newPhotoBytes;
  final String newPhotoExtension;
  final bool removePhoto;
  final int? iconCodepoint;
  final int? colorValue;
}

Future<AvatarEdit?> showAvatarEditor(
  BuildContext context, {
  required String? username,
  required AvatarInfo current,
}) {
  return showModalBottomSheet<AvatarEdit>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => _AvatarEditorSheet(username: username, current: current),
  );
}

class _AvatarEditorSheet extends StatefulWidget {
  const _AvatarEditorSheet({required this.username, required this.current});

  final String? username;
  final AvatarInfo current;

  @override
  State<_AvatarEditorSheet> createState() => _AvatarEditorSheetState();
}

class _AvatarEditorSheetState extends State<_AvatarEditorSheet> {
  XFile? _newPhoto;
  Uint8List? _newPhotoBytes;
  late bool _hasPhoto = widget.current.photoUrl != null;
  late int? _icon = widget.current.iconCodepoint;
  late int? _color = widget.current.colorValue;

  Future<void> _pickPhoto() async {
    // Resized on-device so uploads stay small (bucket limit is 2 MB).
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (photo == null) return;
    final bytes = await photo.readAsBytes();
    if (!mounted) return;
    setState(() {
      _newPhoto = photo;
      _newPhotoBytes = bytes;
      _hasPhoto = true;
    });
  }

  // Bucket accepts jpeg/png/webp; the picker re-encodes most other formats.
  String _photoExtension(XFile? photo) {
    final ext = photo?.name.split('.').last.toLowerCase();
    return switch (ext) {
      'png' => 'png',
      'webp' => 'webp',
      _ => 'jpg',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final previewAvatar = AvatarInfo(
      // A freshly picked photo has no URL yet, so preview it from the file.
      photoUrl: _newPhoto == null && _hasPhoto ? widget.current.photoUrl : null,
      iconCodepoint: _icon,
      colorValue: _color,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Profile icon',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppFontSize.subheadline,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween(begin: 0.9, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: _newPhoto != null
                  ? CircleAvatar(
                      key: ValueKey(_newPhoto!.path),
                      radius: 48,
                      foregroundImage: MemoryImage(_newPhotoBytes!),
                    )
                  : ProfileAvatar(
                      key: ValueKey('$_hasPhoto-$_icon-$_color'),
                      username: widget.username,
                      avatar: previewAvatar,
                      radius: 48,
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _pickPhoto,
                icon: const AppIcon(Icons.photo_library_outlined),
                label: Text(_hasPhoto ? 'Change photo' : 'Upload photo'),
              ),
              if (_hasPhoto)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _newPhoto = null;
                    _newPhotoBytes = null;
                    _hasPhoto = false;
                  }),
                  icon: const AppIcon(Icons.delete_outline),
                  label: const Text('Remove photo'),
                  style: TextButton.styleFrom(foregroundColor: colors.error),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _hasPhoto ? 'Icon (shown if your photo can’t load)' : 'Icon',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppFontSize.body,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 6,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              _IconChoice(
                selected: _icon == null,
                tooltip: 'Use initial',
                onTap: () => setState(() => _icon = null),
                child: Text(
                  (widget.username?.trim().isNotEmpty ?? false)
                      ? widget.username!.trim()[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    fontSize: AppFontSize.large,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final icon in availableAvatarIcons)
                _IconChoice(
                  selected: _icon == icon.codePoint,
                  tooltip: 'Choose icon',
                  onTap: () => setState(() => _icon = icon.codePoint),
                  child: AppIcon(icon),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Colour',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppFontSize.body,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final color in availableAvatarColors)
                Semantics(
                  button: true,
                  selected: _color == color.toARGB32(),
                  label: 'Avatar colour',
                  child: GestureDetector(
                    onTap: () => setState(() => _color = color.toARGB32()),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == color.toARGB32()
                              ? colors.onSurface
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(
              AvatarEdit(
                newPhotoBytes: _newPhotoBytes,
                newPhotoExtension: _photoExtension(_newPhoto),
                removePhoto: !_hasPhoto && widget.current.photoUrl != null,
                iconCodepoint: _icon,
                colorValue: _color,
              ),
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: const Text(
              'Save',
              style: TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.selected,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: selected ? colors.primaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? colors.primary : colors.outlineVariant,
              ),
            ),
            alignment: Alignment.center,
            child: IconTheme(
              data: IconThemeData(color: colors.onSurface),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: colors.onSurface),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
