import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme.dart';
import 'screen_nav.dart';

// The top bar of Today in the Mix 3 kit: the sticker logo on the left, the
// language pill, then rules and profile as two round icons. It replaces the
// badge, the zigzag title and the three-entry row on this screen only, the
// other screens keep ScreenHeader until their own brick.
//
// The language switcher stays here although the canvas drops it, Clement's
// call 9 Oct: it is a shipped feature and the testers play in three
// languages. The profile circle carries the player's first letter.
//
// The crew page reuses it with a title beside the logo, the crew's name over
// a small count, and without the language pill, which does not fit beside a
// title: the language lives on the profile.
//
// With `onTeam` set, the rules and profile circles give way to one three dot
// button on the right, Clement's call 19 Oct 2026, whose menu lists Team,
// Profile and Rules in that order. The title then opens the team page too.
class TodayBar extends StatelessWidget {
  const TodayBar({
    super.key,
    required this.initial,
    required this.onRules,
    required this.onProfile,
    this.title,
    this.subtitle,
    this.showLanguage = true,
    this.onTeam,
    this.onTitleTap,
  });

  // First letter of the pseudo, null until it loads.
  final String? initial;
  final VoidCallback onRules;
  final VoidCallback onProfile;
  // The crew page's title block, beside the logo. Null on Today.
  final String? title;
  final String? subtitle;
  final bool showLanguage;
  // Set on the team page: the three dot menu replaces the two circles.
  final VoidCallback? onTeam;
  // Tapping the title block, the team page's way in.
  final VoidCallback? onTitleTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTitleTap,
            child: Row(
              children: [
                const LogoSticker(),
                if (title != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: .start,
                      mainAxisSize: .min,
                      children: [
                        Text(
                          title!.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium?.copyWith(
                            fontSize: 18,
                            height: 1,
                            color: SpotColors.textPrimary,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (showLanguage) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(SpotRadius.ctaQuiet),
              border: Border.all(
                color: SpotColors.pureWhite.withValues(alpha: 0.3),
              ),
            ),
            child: LanguageEntry(text: text, l10n: l10n),
          ),
          const SizedBox(width: 6),
        ],
        if (onTeam != null)
          _MoreMenu(onTeam: onTeam!, onProfile: onProfile, onRules: onRules)
        else ...[
          _RoundEntry(
            label: l10n.commonRules,
            onTap: onRules,
            borderColor: SpotColors.pureWhite.withValues(alpha: 0.3),
            child: Text(
              '?',
              style: text.labelLarge?.copyWith(
                fontSize: 13,
                color: SpotColors.textPrimary,
              ),
            ),
          ),
          _RoundEntry(
            label: l10n.commonProfile,
            onTap: onProfile,
            fill: SpotColors.electricViolet.withValues(alpha: 0.3),
            borderColor: SpotColors.pureWhite.withValues(alpha: 0.14),
            child: initial == null || initial!.isEmpty
                ? const Icon(Icons.person, size: 16, color: SpotColors.pureWhite)
                : Text(
                    initial!.substring(0, 1).toUpperCase(),
                    style: text.labelLarge?.copyWith(
                      fontSize: 13,
                      color: SpotColors.textPrimary,
                    ),
                  ),
          ),
        ],
      ],
    );
  }
}

enum _BarMenu { team, profile, rules }

// The three dot button and its dropdown, in the order Clement asked: Team,
// Profile, Rules. A 44 point touch target on the right edge.
class _MoreMenu extends StatelessWidget {
  const _MoreMenu({
    required this.onTeam,
    required this.onProfile,
    required this.onRules,
  });

  final VoidCallback onTeam;
  final VoidCallback onProfile;
  final VoidCallback onRules;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    PopupMenuItem<_BarMenu> item(_BarMenu value, String label) =>
        PopupMenuItem<_BarMenu>(
          value: value,
          child: Text(
            label,
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        );
    return PopupMenuButton<_BarMenu>(
      tooltip: l10n.memberActionMore,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 160),
      icon: const Icon(Icons.more_vert, color: SpotColors.textPrimary),
      color: SpotColors.surfaceDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: SpotColors.pureWhite.withValues(alpha: 0.14)),
      ),
      offset: const Offset(0, 44),
      onSelected: (choice) => switch (choice) {
        _BarMenu.team => onTeam(),
        _BarMenu.profile => onProfile(),
        _BarMenu.rules => onRules(),
      },
      itemBuilder: (_) => [
        item(_BarMenu.team, l10n.commonTeam),
        item(_BarMenu.profile, l10n.commonProfile),
        item(_BarMenu.rules, l10n.commonRules),
      ],
    );
  }
}

// The brand mark as a sticker: violet square tilted 6 degrees, black 3 border,
// the Anton "a" and a lime dot on its corner.
//
// 38 in a top bar. The way in and the welcome draw it larger, everything in
// it scales off `size`.
class LogoSticker extends StatelessWidget {
  const LogoSticker({
    super.key,
    this.size = 38,
    this.dotKey,
    this.hideDot = false,
  });

  final double size;
  // The opening paints the dot itself, all the way down onto the sticker, so
  // the sticker's own is kept laid out but unseen: shown, it appears beside
  // the travelling one as the lime screen shrinks.
  final bool hideDot;
  // Lets the opening measure where the lime dot sits, so the lime screen
  // can shrink into exactly that circle.
  final Key? dotKey;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final k = size / 38;
    return Transform.rotate(
      angle: -0.105, // -6 degrees
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: SpotColors.electricViolet,
          borderRadius: BorderRadius.circular(11 * k),
          border: const Border.fromBorderSide(BorderSide(
            color: SpotColors.stickerBlack,
            width: SpotSizes.stickerBorder,
          )),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Text(
              'a',
              style: text.titleMedium?.copyWith(
                fontSize: 19 * k,
                color: SpotColors.pureWhite,
              ),
            ),
            Positioned(
              bottom: -7 * k,
              right: -7 * k,
              child: Opacity(
                opacity: hideDot ? 0 : 1,
                child: Container(
                  key: dotKey,
                  width: 13 * k,
                  height: 13 * k,
                  decoration: const BoxDecoration(
                    color: SpotColors.bratLime,
                    shape: BoxShape.circle,
                    border: Border.fromBorderSide(BorderSide(
                      color: SpotColors.stickerBlack,
                      width: SpotSizes.stickerBorder,
                    )),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// A 33 point circle inside a 44 point touch target.
class _RoundEntry extends StatelessWidget {
  const _RoundEntry({
    required this.label,
    required this.onTap,
    required this.borderColor,
    required this.child,
    this.fill,
  });

  final String label;
  final VoidCallback onTap;
  final Color borderColor;
  final Color? fill;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 33,
              height: 33,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor, width: 1.5),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
