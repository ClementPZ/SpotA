// The language the app runs in, and the one place that decides it.
//
// Flutter resolves the locale from the device on its own, which is right for
// a player whose phone is already in their language. It is useless for
// reviewing the copy: reading the French screens meant switching the whole
// phone in iOS Settings and back. So the choice is an override, stored on the
// device, with null meaning "follow the phone" rather than a fourth value.
//
// It lives outside any widget on purpose. The daily reminder is scheduled
// with no BuildContext in reach (notifications.dart), and it has to speak the
// language the player picked, not the one the phone is set to.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_localizations.dart';

// The override, null when the player has never picked. MaterialApp listens to
// it, so writing here rebuilds every screen in the new language.
final ValueNotifier<Locale?> appLocale = ValueNotifier<Locale?>(null);

const String _kPrefKey = 'app_locale';

// What the switcher shows, and what the menu lists. Endonyms: a French
// speaker looks for "Français", never for "French". They are the same three
// strings whatever the interface language, so they are not translated and
// they carry no ARB key.
String languageLabel(Locale locale) => switch (locale.languageCode) {
      'fr' => 'Français',
      'es' => 'Español',
      _ => 'English',
    };

// Read before runApp so the first frame is already in the right language. A
// failed read is not fatal, it just leaves the app following the phone.
Future<void> loadSavedLocale() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kPrefKey);
    if (code == null) return;
    // Guard against a code left behind by a language the app no longer
    // ships. Without this, dropping an ARB file would strand whoever had
    // picked it on a locale with no delegate.
    final known = AppLocalizations.supportedLocales
        .any((l) => l.languageCode == code);
    if (known) appLocale.value = Locale(code);
  } catch (e) {
    debugPrint('[locale] read failed, following the device: $e');
  }
}

// Sets the language and remembers it. The notifier is written FIRST so the
// screen turns over immediately, and a storage failure costs the persistence,
// never the switch itself.
Future<void> setAppLocale(Locale locale) async {
  appLocale.value = locale;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefKey, locale.languageCode);
  } catch (e) {
    debugPrint('[locale] write failed, the choice lasts this session: $e');
  }
}

// The language actually in force, for code with no BuildContext to read.
// Going through supportedLocales rather than taking the first device locale
// is what keeps a phone set to German on English instead of throwing.
Locale resolvedLocale() {
  final override = appLocale.value;
  if (override != null) return override;
  return basicLocaleListResolution(
    WidgetsBinding.instance.platformDispatcher.locales,
    AppLocalizations.supportedLocales,
  );
}
