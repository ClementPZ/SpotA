import 'package:flutter/material.dart';

import '../config.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import 'invite_friends.dart';

// The rules, shown once between Joined and Today, and reachable again from
// the profile.
// Nothing in the app used to state them. The only place the game was ever
// explained was the invite message, which nobody re-reads once they are in,
// so a tester nobody briefed by hand did not know the feed was gated, that
// the dare is daily, or that the camera is not optional.
// Deliberately short: four rules and a handful of icons. A wall of text at this
// point is skipped, and a skipped rule is worse than no rule.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, this.isOnboarding = true});

  // Straight after Joined this screen owns the way forward, so it replaces
  // itself with the invite friends step, which goes on to Today. Opened from
  // the profile it just pops.
  final bool isOnboarding;

  void _done(BuildContext context) {
    if (!isOnboarding) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const InviteFriendsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpotSizes.screenPadH,
            vertical: SpotSizes.screenPadV,
          ),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              const SizedBox(height: 8),
              MissionCard(text: l10n.rulesHeader, marked: true),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    _rule(text, 0, l10n.rulesOneTitle, l10n.rulesOneBody),
                    _rule(text, 1, l10n.rulesTwoTitle, l10n.rulesTwoBody),
                    _rule(text, 2, l10n.rulesThreeTitle, l10n.rulesThreeBody),
                    // Written off the constant so the rule cannot drift from
                    // the cap the crew page actually enforces.
                    _rule(text, 3, l10n.rulesFourTitle,
                        l10n.rulesFourBody(kFreeSpotsPerDay)),
                    const SizedBox(height: 6),
                    // What a player can do on a spot, on one calm card.
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                      decoration: BoxDecoration(
                        color: SpotColors.surfaceDark,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: SpotColors.pureWhite.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: .start,
                        children: [
                          Text(
                            l10n.rulesLegendTitle.toUpperCase(),
                            style: text.labelSmall,
                          ),
                          const SizedBox(height: 12),
                          _legend(text, Icons.add_reaction_outlined,
                              l10n.rulesLegendReact),
                          _legend(text, Icons.chat_bubble_outline,
                              l10n.rulesLegendComment),
                          if (kFavoritesEnabled)
                            _legend(text, Icons.bookmark_border,
                                l10n.rulesLegendFavorite),
                          _legend(text, Icons.delete_outline,
                              l10n.rulesLegendDelete),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SpotButton(label: l10n.rulesCta, onPressed: () => _done(context)),
            ],
          ),
        ),
      ),
    );
  }

  // One rule: its number on a small violet sticker, each tilted its own way.
  Widget _rule(TextTheme text, int index, String title, String body) {
    const tilts = [-0.105, 0.087, -0.07, 0.105];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          Transform.rotate(
            angle: tilts[index % tilts.length],
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: SpotColors.electricViolet,
                borderRadius: BorderRadius.circular(10),
                border: const Border.fromBorderSide(BorderSide(
                  color: SpotColors.stickerBlack,
                  width: SpotSizes.stickerBorder,
                )),
              ),
              child: Text(
                '${index + 1}',
                style: text.titleMedium?.copyWith(
                  fontSize: 17,
                  height: 1.1,
                  color: SpotColors.pureWhite,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(title, style: text.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(body, style: text.bodySmall?.copyWith(height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(TextTheme text, IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: SpotColors.violetSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: text.bodySmall?.copyWith(
                height: 1.45,
                color: SpotColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
