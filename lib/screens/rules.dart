import 'package:flutter/material.dart';

import '../config.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import 'today.dart';

// The rules, shown once between Joined and Today, and reachable again from
// the profile.
// Nothing in the app used to state them. The only place the game was ever
// explained was the invite message, which nobody re-reads once they are in,
// so a tester nobody briefed by hand did not know the feed was gated, that
// the dare is daily, or that the camera is not optional.
// Deliberately short: three rules and three icons. A wall of text at this
// point is skipped, and a skipped rule is worse than no rule.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, this.isOnboarding = true});

  // Straight after Joined this screen owns the way forward, so it replaces
  // itself with Today. Opened from the profile it just pops.
  final bool isOnboarding;

  void _done(BuildContext context) {
    if (!isOnboarding) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const TodayScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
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
              const ScreenHeader(label: 'How it', labelRest: 'works'),
              const SizedBox(height: 28),
              Expanded(
                child: ListView(
                  children: [
                    _rule(text, '1', 'One dare a day.',
                        'The same one for your whole crew, every day.'),
                    _rule(text, '2', 'Both cameras.',
                        'What you spotted, then your face. Shot on the '
                        'spot, never from your camera roll.'),
                    _rule(text, '3', 'Post to see.',
                        'The crew page stays shut until your own spot '
                        'is in.'),
                    // Written off the constant so the rule cannot drift from
                    // the cap the crew page actually enforces.
                    _rule(text, '4', 'Bonus spots.',
                        'Off-dare, any time, $kFreeSpotsPerDay a day. They '
                        'land on the crew page all the same.'),
                    const SizedBox(height: 28),
                    // Violet, not lime: the section is about somebody
                    // else's SPOT, and SpotIntent.spot is violet. Lime is
                    // the selfy colour, so it read as the wrong half of
                    // the pair here.
                    Text('On someone else\'s spot',
                        style: text.titleLarge
                            ?.copyWith(color: SpotColors.electricViolet)),
                    const SizedBox(height: 14),
                    _legend(text, Icons.check, 'Yeah, that is the thing.'),
                    _legend(text, Icons.stars,
                        'Best of the day. One vote per dare, spend it well.'),
                    if (kFavoritesEnabled)
                      _legend(text, Icons.favorite, 'Keep it in your album.'),
                    _legend(text, Icons.cancel_outlined,
                        'Delete your post. Never anyone else\'s.'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SpotButton(label: 'Got it', onPressed: () => _done(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rule(TextTheme text, String n, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          SizedBox(
            width: 34,
            child: Text(n,
                style: text.titleLarge?.copyWith(color: SpotColors.electricViolet)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(title, style: text.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(body, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(TextTheme text, IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Icon(icon, size: 22, color: SpotColors.pureWhite),
          ),
          Expanded(child: Text(label, style: text.bodySmall)),
        ],
      ),
    );
  }
}
