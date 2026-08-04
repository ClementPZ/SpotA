import 'package:flutter/material.dart';

import '../main.dart';
import '../theme.dart';
import '../widgets/screen_header.dart';
import '../widgets/spot_title.dart';
import 'capture.dart';
import 'feed.dart';

// Ecran Today (etape 4): le prompt du jour + l'etat du joueur.
// Pas encore spotte -> CTA "Spot it" (la capture branchera ici, etape 5).
// Deja spotte -> acces au feed du groupe (gate cote app, cf. RLS 0002).
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  bool _loading = true;
  Map<String, dynamic>? _prompt;
  bool _spotted = false;
  String? _groupId; // groupe du joueur, requis pour l'upload du spot

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Date locale au format de la colonne prompts.date (yyyy-MM-dd).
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
    // Le prompt du jour. Si CE fetch echoue, on tombe sur l'etat vide + Retry.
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
    // Groupe du joueur + a-t-il deja spotte aujourd'hui. Non fatal: en cas
    // d'echec on montre quand meme le prompt, la capture reste possible.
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Join or create a crew first.')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CaptureScreen(prompt: prompt, groupId: groupId),
      ),
    );
    // Retour de la capture (spot poste + crew page fermee, ou reset demo):
    // on recharge pour basculer le CTA (Spot it / See community spots).
    await _load();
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
      // Premier mot en lime, comme la maquette (a | happy dog doing...).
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
              // Voir les spots de la crew: lie au spot, donc lime.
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
              const SizedBox(height: 32),
              body,
            ],
          ),
        ),
      ),
    );
  }
}
