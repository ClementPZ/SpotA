import 'package:flutter/material.dart';

import '../main.dart';
import '../notifications.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_title.dart';
import 'capture.dart';
import 'feed.dart';

// Today screen: the prompt of the day plus where the player stands.
// Not spotted yet, the CTA sends them to capture. Already spotted, the crew
// feed unlocks. That gate is enforced app-side only, see RLS 0002.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  bool _loading = true;
  Map<String, dynamic>? _prompt;
  bool _spotted = false;
  String? _groupId; // the player's group, required to upload the spot
  // Starts true so the banner never flashes before we know the real answer.
  bool _remindersOn = true;
  bool _bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Local date, formatted like the prompts.date column (yyyy-MM-dd).
  static String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Map<String, dynamic>? prompt;
    String? groupId;
    var spotted = false;
    // Today's prompt. If THIS fetch fails we fall back to the empty state
    // with a Retry.
    try {
      prompt = await supabase
          .from('prompts')
          .select()
          .eq('date', _todayKey())
          .maybeSingle();
    } catch (e) {
      debugPrint('[today] prompt load failed: $e');
      prompt = null;
    }
    // The player's group, and whether they already spotted today. Not fatal:
    // on failure we still show the prompt and capture stays available.
    final uid = supabase.auth.currentUser?.id;
    if (prompt != null && uid != null) {
      try {
        final me = await supabase
            .from('players')
            .select('group_id')
            .eq('id', uid)
            .maybeSingle();
        groupId = me?['group_id'] as String?;
        final spot = await supabase
            .from('spots')
            .select('id')
            .eq('player_id', uid)
            .eq('prompt_id', prompt['id'] as String)
            .maybeSingle();
        spotted = spot != null;
      } catch (e) {
        debugPrint('[today] group/spotted check failed: $e');
      }
    }
    if (!mounted) return;
    setState(() {
      _prompt = prompt;
      _groupId = groupId;
      _spotted = spotted;
      _loading = false;
    });
    // Stage 2 of the notification ask. Re-arms the reminder for a player who
    // said yes, and tells us whether to offer the banner to one who did not.
    final on = await syncReminder();
    if (!mounted) return;
    setState(() => _remindersOn = on);
  }

  Future<void> _openFeed() async {
    final prompt = _prompt;
    if (prompt == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CommunityFeedScreen(prompt: prompt)),
    );
    await _load();
  }

  Future<void> _spotIt() async {
    final prompt = _prompt;
    final groupId = _groupId;
    if (prompt == null) return;
    if (groupId == null) {
      // The crew lookup failed, which is a network problem rather than a
      // player who never joined. The bare message was a dead end, so it
      // carries a retry now.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Could not reach your crew.'),
          action: SnackBarAction(label: 'Retry', onPressed: () { _load(); }),
        ),
      );
      return;
    }
    final posted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CaptureScreen(prompt: prompt, groupId: groupId),
      ),
    );
    // Reload so the CTA flips between spotting and viewing the crew.
    await _load();
    // The payoff: posting is what unlocks the crew, so open it rather than
    // asking for one more tap.
    if (posted == true && mounted) await _openFeed();
  }

  Future<void> _openReminderSettings() async {
    await openNotificationSettings();
    if (!mounted) return;
    // Back from the system settings page. Re-check rather than assume the
    // player actually flipped the switch.
    final on = await syncReminder();
    if (!mounted) return;
    setState(() => _remindersOn = on);
  }

  // Shown only when the OS is not going to deliver the reminder. By the time
  // a player sees this, iOS has already spent its one system dialog, so the
  // only honest action left is a trip to Settings.
  Widget _reminderBanner(TextTheme text) {
    final at = '$kReminderHour:${kReminderMinute.toString().padLeft(2, '0')}';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SpotColors.surfaceButton,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Text('Turn the daily reminder on', style: text.bodyMedium),
                  const SizedBox(height: 2),
                  Text('One nudge a day at $at, nothing else.',
                      style: text.bodySmall),
                ],
              ),
            ),
            TextButton(
              onPressed: _openReminderSettings,
              child: const Text(
                'Open',
                style: TextStyle(color: SpotColors.bratLime),
              ),
            ),
            IconButton(
              tooltip: 'Dismiss',
              icon: const Icon(Icons.close, size: 18),
              color: SpotColors.textMuted,
              onPressed: () => setState(() => _bannerDismissed = true),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final promptText = _prompt?['text'] as String?;

    Widget body;
    if (_loading) {
      body = const Expanded(
        child: Center(
          child: CircularProgressIndicator(color: SpotColors.bratLime),
        ),
      );
    } else if (promptText == null) {
      body = Expanded(
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Text('Nothing to\nspot today', style: text.displayMedium),
            const SizedBox(height: 12),
            Text('Check back tomorrow.', style: text.bodySmall),
            const Spacer(),
            SpotButton(
              label: 'Retry',
              intent: SpotIntent.system,
              variant: SpotButtonVariant.outlined,
              onPressed: _load,
            ),
          ],
        ),
      );
    } else {
      // First word in lime, as in the mockup (a | happy dog doing...).
      final space = promptText.indexOf(' ');
      final lead =
          space == -1 ? promptText : promptText.substring(0, space + 1);
      final rest = space == -1 ? '' : promptText.substring(space + 1);
      body = Expanded(
        child: Column(
          crossAxisAlignment: .start,
          children: [
            SpotTitle(lead: lead, rest: rest),
            const Spacer(),
            if (_spotted) ...[
              // Viewing the crew's spots is about the spot, so lime.
              SpotButton(
                label: 'See crew spots',
                onPressed: _openFeed,
              ),
            ] else
              SpotButton(label: 'go spot it', onPressed: _spotIt),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              const ScreenHeader(label: 'Today, spot ...', reverse: true),
              if (!_remindersOn && !_bannerDismissed) ...[
                const SizedBox(height: 16),
                _reminderBanner(text),
              ],
              const SizedBox(height: 32),
              body,
            ],
          ),
        ),
      ),
    );
  }
}
