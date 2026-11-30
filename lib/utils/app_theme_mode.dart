import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _darkModePreferenceKey = 'dark_mode_enabled';

final ValueNotifier<bool> isDarkModeEnabled = ValueNotifier(false);

Future<void> loadAppThemePreference() async {
  final preferences = await SharedPreferences.getInstance();
  isDarkModeEnabled.value =
      preferences.getBool(_darkModePreferenceKey) ?? false;
}

Future<void> setDarkModeEnabled(bool enabled) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = await preferences.setBool(_darkModePreferenceKey, enabled);
  if (!saved) {
    throw StateError('Could not save the dark mode preference.');
  }
  isDarkModeEnabled.value = enabled;
}
