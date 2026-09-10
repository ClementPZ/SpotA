// Which language a dare is read in, the one place that picks the column, and
// the day a dare belongs to as the player reads it.
//
// The dares live in the database, not in the ARB files, so gen_l10n never sees
// them: `prompts` carries text, text_fr and text_es (0012_prompt_locales.sql)
// and the client chooses. Until this file existed every screen read `text`
// straight, which meant the three-language seed was written and never shown.
//
// It takes a row rather than a BuildContext on purpose. resolvedLocale() is
// the same source the daily reminder uses with no context in reach, so a
// player who picked French in the profile reads French everywhere, including
// on a phone set to English.

import 'locale.dart';

// The dare. English `text` is the fallback and that is deliberate: the
// translation columns are nullable, so a date seeded before its translation
// landed must degrade to English rather than to an empty screen. An empty
// string means there is no dare at all, which is how a free spot reads.
String promptText(Map<String, dynamic>? prompt) {
  if (prompt == null) return '';
  final translated = switch (resolvedLocale().languageCode) {
    'fr' => prompt['text_fr'] as String?,
    'es' => prompt['text_es'] as String?,
    _ => null,
  };
  final value = translated?.trim();
  if (value != null && value.isNotEmpty) return value;
  return (prompt['text'] as String? ?? '').trim();
}

// The solo fallback shown small under the dare, null when the dare has none.
// Only the SOCIAL rows carry one (20260823161500_prompt_hints.sql): every
// Saturday asks a second person for something, and a player home alone had
// nothing to do at all.
//
// NO cross-language fallback here, unlike the dare above. A missing dare would
// leave an empty screen, so English is better than nothing; a missing hint
// just renders nothing, and an English sentence under a French dare is worse
// than the blank it replaces.
String? promptHint(Map<String, dynamic>? prompt) {
  if (prompt == null) return null;
  final value = switch (resolvedLocale().languageCode) {
    'fr' => prompt['hint_fr'] as String?,
    'es' => prompt['hint_es'] as String?,
    _ => prompt['hint'] as String?,
  };
  final trimmed = value?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

// A date in the yyyy-MM-dd shape `prompts.date` and every spot carry. Local
// time on purpose: the dare of the day is the player's day, not UTC's.
String dateKey(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d';
}

// Today, the one every screen asks for.
String todayKey() => dateKey(DateTime.now());

// A dare's day, as a heading. Today is named, every other day is dated.
//
// Still English months, deliberately. The right fix is intl's DateFormat,
// which changes the rendering ('21 Aug' becomes 'Aug 21' in English) and has
// no business riding along in a string extraction. I18N.md step 2.
String dayLabel(String date, String todayLabel) {
  if (date == todayKey()) return todayLabel;
  final parts = date.split('-');
  if (parts.length != 3) return date;
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final m = (int.tryParse(parts[1]) ?? 1).clamp(1, 12);
  final d = int.tryParse(parts[2]) ?? 0;
  return '$d ${months[m - 1]}';
}
