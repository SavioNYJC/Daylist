import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class AppearanceSections {
  static const myPlaylists = 'my_playlists';
  static const todaysPlaylist = 'todays_playlist';
  static const playlistEvent = 'playlist_event';
  static const blends = 'blends';
  static const todaysBlend = 'todays_blend';
  static const blendEvent = 'blend_event';

  static const labels = <String, String>{
    myPlaylists: 'My Playlists',
    todaysPlaylist: "Today's Playlist",
    playlistEvent: 'Playlist Event View',
    blends: 'My Blends',
    todaysBlend: "Today's Blend",
    blendEvent: 'Blend Event View',
  };
}

final ValueNotifier<String?> customBackgroundPath = ValueNotifier(null);
final ValueNotifier<double> eventCardOpacity = ValueNotifier(1.0);
final ValueNotifier<Color?> paletteAccent = ValueNotifier(null);

const _eventCardOpacityKey = 'appearance_event_card_opacity';
const _backgroundKey = 'appearance_background';
const _paletteKey = 'appearance_palette_accent';

abstract final class AppearancePresets {
  static const midnight = 'preset_midnight';
  static const ocean = 'preset_ocean';
  static const sunset = 'preset_sunset';
  static const forest = 'preset_forest';
  static const lavender = 'preset_lavender';
  static const charcoal = 'preset_charcoal';

  static const labels = <String, String>{
    midnight: 'Midnight',
    ocean: 'Ocean',
    sunset: 'Sunset',
    forest: 'Forest',
    lavender: 'Lavender',
    charcoal: 'Charcoal',
  };

  static const gradients = <String, List<Color>>{
    midnight: [Color(0xFF172A54), Color(0xFF405B86), Color(0xFF7B91C7)],
    ocean: [Color(0xFF123F67), Color(0xFF2C7DA0), Color(0xFF89C2D9)],
    sunset: [Color(0xFF4A2A58), Color(0xFFAF5D63), Color(0xFFF2B880)],
    forest: [Color(0xFF173B32), Color(0xFF3D7057), Color(0xFF91A38A)],
    lavender: [Color(0xFF392B5F), Color(0xFF755C9A), Color(0xFFC5A8D6)],
    charcoal: [Color(0xFF17181D), Color(0xFF3A3D46), Color(0xFF777C86)],
  };
}

bool hasActiveCustomBackground() {
  final path = customBackgroundPath.value;
  if (path == null) return false;
  return AppearancePresets.gradients.containsKey(path) ||
      File(path).existsSync();
}

Future<void> loadAppearancePreferences() async {
  final preferences = await SharedPreferences.getInstance();
  customBackgroundPath.value = preferences.getString(_backgroundKey);
  eventCardOpacity.value = preferences.getDouble(_eventCardOpacityKey) ?? 1.0;

  final accent = preferences.getInt(_paletteKey);
  paletteAccent.value = accent == null ? null : Color(accent);
}

Future<void> setCustomBackground(String? path) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = path == null
      ? await preferences.remove(_backgroundKey)
      : await preferences.setString(_backgroundKey, path);
  if (!saved) throw StateError('Could not save the background.');
  customBackgroundPath.value = path;
  if (path != null) {
    await setEventCardOpacity(0.9);
  } else {
    await setEventCardOpacity(1.0);
  }
}

Future<void> setEventCardOpacity(double opacity) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = await preferences.setDouble(_eventCardOpacityKey, opacity);
  if (!saved) throw StateError('Could not save the event card opacity.');
  eventCardOpacity.value = opacity;
}

Future<void> setPaletteAccent(Color? color) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = color == null
      ? await preferences.remove(_paletteKey)
      : await preferences.setInt(_paletteKey, color.toARGB32());
  if (!saved) throw StateError('Could not save the palette selection.');
  paletteAccent.value = color;
}

class SectionAppearance extends StatelessWidget {
  const SectionAppearance({
    super.key,
    required this.section,
    required this.child,
  });

  final String section;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: customBackgroundPath,
      builder: (context, path, _) {
        final isPreset =
            path != null && AppearancePresets.gradients.containsKey(path);
        final hasCustomBackground =
            path != null && (isPreset || File(path).existsSync());
        if (!hasCustomBackground) {
          return child;
        }

        return Stack(
          children: [
            if (isPreset)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppearancePresets.gradients[path]!,
                    ),
                  ),
                ),
              )
            else
              Positioned.fill(
                child: Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      ColoredBox(color: Theme.of(context).colorScheme.surface),
                ),
              ),
            child,
          ],
        );
      },
    );
  }
}
