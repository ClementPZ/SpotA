import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../locale.dart';
import '../theme.dart';

// The three entries that ride under the zigzag on Today and on the crew page:
// language, rules, profile, in that order, on one line, always visible.
//
// One widget and not two copies, because the two screens a player actually
// lives on have to carry the SAME row. Before this, Today had rules and
// profile as bare icons on the title line with the language alone underneath,
// and the crew page had profile and nothing else: three entries, three
// different places, and the crew page silently missing two of them.
//
// Labels are back. They were dropped for icons while they rode the title
// line, where they had to fit beside a 28 point dare. Under the zigzag the
// line is theirs, so the name sits on screen instead of hiding in a tooltip.
// All three white: none of them is what its screen is for, DESIGN.md.
class ScreenNav extends StatelessWidget {
  const ScreenNav({
    super.key,
    required this.onRules,
    required this.onProfile,
  });

  final VoidCallback onRules;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    // scaleDown and not a plain Align: the widest case is a French or Spanish
    // endonym next to two translated labels, which fits on a modern phone and
    // has no margin left over. A narrow screen or a longer language added
    // later shrinks the row instead of striping it, and nothing ever grows.
    return Align(
      alignment: Alignment.centerRight,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: .min,
          children: [
            LanguageEntry(text: text, l10n: l10n),
            _NavEntry(
              icon: const Text('🙋🏼‍♂️', style: TextStyle(fontSize: 16)),
              label: l10n.commonRules,
              onPressed: onRules,
            ),
            _NavEntry(
              icon: const Icon(Icons.person, size: 16,
                  color: SpotColors.pureWhite),
              label: l10n.commonProfile,
              onPressed: onProfile,
            ),
          ],
        ),
      ),
    );
  }
}

// One entry: icon then label, both white, at body-small size. The padding is
// tight so three of them share a line, and the minimum height keeps a 40
// point touch target under a 13 point label.
class _NavEntry extends StatelessWidget {
  const _NavEntry({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final Widget icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: icon,
      label: Text(
        label,
        style: text.bodySmall?.copyWith(color: SpotColors.pureWhite),
      ),
    );
  }
}

// The language switcher, first of the three. The menu lists the three
// endonyms and marks the one in force, the button carries it beside a neutral
// flag. Never a country flag: Spanish is not Spain and English is not
// England, and a test opening on three languages at once is the wrong place
// to imply otherwise.
//
// The menu is forced onto surfaceDark because Material renders a popup white
// by default, which on a black screen reads as a different app.
class LanguageEntry extends StatelessWidget {
  const LanguageEntry({super.key, required this.text, required this.l10n});

  final TextTheme text;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final current = Localizations.localeOf(context);
    return PopupMenuButton<Locale>(
      tooltip: l10n.commonLanguage,
      color: SpotColors.surfaceDark,
      onSelected: (locale) { setAppLocale(locale); },
      itemBuilder: (_) => [
        for (final locale in AppLocalizations.supportedLocales)
          PopupMenuItem<Locale>(
            value: locale,
            child: Text(
              languageLabel(locale),
              style: text.bodyMedium?.copyWith(
                color: locale.languageCode == current.languageCode
                    ? SpotColors.electricViolet
                    : SpotColors.pureWhite,
                fontWeight: locale.languageCode == current.languageCode
                    ? FontWeight.w800
                    : FontWeight.normal,
              ),
            ),
          ),
      ],
      // Same metrics as _NavEntry so the three read as one row rather than
      // as a switcher with two buttons bolted on.
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          mainAxisSize: .min,
          children: [
            const Icon(Icons.outlined_flag, size: 16,
                color: SpotColors.pureWhite),
            const SizedBox(width: 8),
            Text(languageLabel(current),
                style: text.bodySmall?.copyWith(color: SpotColors.pureWhite)),
          ],
        ),
      ),
    );
  }
}
