import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../config.dart';
import '../main.dart';
import '../theme.dart';

// Un spot de la crew: photos signees (bucket prive) + meta pour le feed
// (jour et texte du prompt), la suppression (chemins bucket) et l'identite
// (couleur membre stable via playerId).
class MemberSpot {
  const MemberSpot({
    required this.id,
    required this.playerId,
    required this.displayName,
    required this.spotUrl,
    required this.spotPath,
    this.selfieUrl,
    this.selfiePath,
    this.location,
    required this.promptDate,
    required this.promptText,
    this.isFree = false,
    this.validationCount = 0,
    this.validatedByMe = false,
    this.isFirstSpot = false,
    this.isTopSpot = false,
    this.upvoteCount = 0,
    this.upvotedByMe = false,
  });

  final String id;
  final String playerId;
  final String displayName;
  final String spotUrl;
  final String spotPath; // chemin bucket, requis pour la suppression
  final String? selfieUrl; // absent si le joueur a saute le selfie
  final String? selfiePath;
  final String? location;
  final String promptDate; // yyyy-MM-dd, groupement par jour du feed
  final String promptText;
  final bool isFree; // capture libre, hors prompt du jour
  final int validationCount; // votes "c'est bien le spot du jour" de la crew
  final bool validatedByMe;
  // Faits de jeu a l'echelle de la communaute, rendus par un cadre degrade et
  // un badge sur la vignette. Cumulables.
  final bool isFirstSpot; // premier a spotter ce prompt
  final bool isTopSpot; // le plus upvote sur ce prompt
  final int upvoteCount;
  final bool upvotedByMe;

  // Le spot a passe le seuil de validation par les pairs. A ne pas confondre
  // avec validatedByMe, qui n'est que MON vote.
  bool get isValidated => validationCount >= kValidationThreshold;

  // Un seul cadre possible: le trophee prime sur la vitesse. Les deux badges,
  // eux, restent affiches (cf. SpotTile).
  SpotDistinction get distinction => isTopSpot
      ? SpotDistinction.topSpot
      : (isFirstSpot ? SpotDistinction.firstSpot : SpotDistinction.none);
}

// Member page (maquettes "Sammy's spot" / "Sammy's selfy"): une photo en plein
// ecran, l'autre en incrustation, un tap permute. Le pseudo porte la couleur
// membre. Poke = confetti (pas de push en MVP). Favori = marque-page perso.
// Un spot a soi peut etre supprime (ligne + fichiers).
class MemberSpotScreen extends StatefulWidget {
  const MemberSpotScreen({
    super.key,
    required this.member,
    required this.isMine,
    required this.isFavorite,
  });

  final MemberSpot member;
  final bool isMine;
  final bool isFavorite;

  @override
  State<MemberSpotScreen> createState() => _MemberSpotScreenState();
}

class _MemberSpotScreenState extends State<MemberSpotScreen> {
  // Deux salves, comme le confetti du disclaimer du portfolio.
  late final ConfettiController _burst1;
  late final ConfettiController _burst2;
  bool _showSelfie = false;
  late bool _fav = widget.isFavorite;
  late bool _validated = widget.member.validatedByMe; // MON vote
  late int _valCount = widget.member.validationCount;
  // Etat du spot aux yeux de la communaute, distinct de mon propre vote.
  bool get _isValidated => _valCount >= kValidationThreshold;
  late bool _upvoted = widget.member.upvotedByMe;
  late int _upCount = widget.member.upvoteCount;
  // Le feed recharge au retour si favori/validation/suppression ont change.
  bool _changed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _burst1 = ConfettiController(duration: const Duration(milliseconds: 400));
    _burst2 = ConfettiController(duration: const Duration(milliseconds: 400));
  }

  @override
  void dispose() {
    _burst1.dispose();
    _burst2.dispose();
    super.dispose();
  }

  void _poke() {
    _burst1.play();
    _burst2.play();
  }

  void _swap() => setState(() => _showSelfie = !_showSelfie);

  Future<void> _toggleFavorite() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final next = !_fav;
    setState(() => _fav = next);
    _changed = true;
    try {
      if (next) {
        await supabase.from('favorites').upsert({
          'player_id': uid,
          'spot_id': widget.member.id,
        });
      } else {
        await supabase
            .from('favorites')
            .delete()
            .eq('player_id', uid)
            .eq('spot_id', widget.member.id);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _fav = !next);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Favorite failed: $e')));
    }
  }

  // Validation par les pairs ("est-ce bien le spot du jour ?"): un vote par
  // joueur et par spot, pas sur son propre spot.
  Future<void> _toggleValidation() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final next = !_validated;
    setState(() {
      _validated = next;
      _valCount += next ? 1 : -1;
    });
    _changed = true;
    try {
      if (next) {
        await supabase.from('validations').upsert({
          'spot_id': widget.member.id,
          'voter_id': uid,
        });
      } else {
        await supabase
            .from('validations')
            .delete()
            .eq('spot_id', widget.member.id)
            .eq('voter_id', uid);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _validated = !next;
        _valCount += next ? -1 : 1;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Validation failed: $e')));
    }
  }

  // Upvote "meilleur spot du jour": UN seul par joueur et par prompt. Poser
  // son vote ici le retire donc automatiquement du spot precedemment choisi,
  // d'ou le RPC set_upvote (atomique) plutot qu'un simple insert.
  Future<void> _toggleUpvote() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final next = !_upvoted;
    setState(() {
      _upvoted = next;
      _upCount += next ? 1 : -1;
    });
    _changed = true;
    try {
      if (next) {
        await supabase.rpc(
          'set_upvote',
          params: {'p_spot_id': widget.member.id},
        );
      } else {
        await supabase
            .from('upvotes')
            .delete()
            .eq('spot_id', widget.member.id)
            .eq('voter_id', uid);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _upvoted = !next;
        _upCount += next ? -1 : 1;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Upvote failed: $e')));
    }
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this spot?'),
        content: const Text('Removes your spot and its photos for the crew.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) await _delete();
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    final m = widget.member;
    try {
      await supabase.from('spots').delete().eq('id', m.id);
      await supabase.storage.from('spots').remove([
        m.spotPath,
        if (m.selfiePath != null) m.selfiePath!,
      ]);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final m = widget.member;
    // Grande photo et incrustation, permutables.
    final bigUrl = _showSelfie ? m.selfieUrl! : m.spotUrl;
    final insetUrl = _showSelfie ? m.spotUrl : m.selfieUrl;
    // L'ecran prend la couleur de ce qu'il montre en grand.
    final intent = _showSelfie ? SpotIntent.self : SpotIntent.spot;
    final insetIntent = _showSelfie ? SpotIntent.spot : SpotIntent.self;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            bigUrl,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                const ColoredBox(color: SpotColors.surfaceDark),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SpotSizes.screenPadH,
                vertical: SpotSizes.screenPadV,
              ),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  // Encart pleine largeur, badge superpose en haut a droite.
                  Stack(
                    children: [
                      _headerBox(text, m, intent),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: SvgPicture.asset(
                          'assets/brand/spot_a_default.svg',
                          width: 36,
                          height: 36,
                        ),
                      ),
                    ],
                  ),
                  if (m.location != null || _isValidated) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (m.location != null) _locationChip(text, m.location!),
                        // Seuil atteint: le spot est valide par les pairs.
                        if (_isValidated) _validatedChip(text),
                      ],
                    ),
                  ],
                  const Spacer(),
                  if (insetUrl != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: _inset(insetUrl, insetIntent),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SpotButton(
                          label: 'Poke ${m.displayName}',
                          onPressed: _poke,
                        ),
                      ),
                      const SizedBox(width: 12),
                      _favButton(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Validation par les pairs. Le CTA porte MON vote (le statut
                  // de la communaute, lui, est le chip sous le titre). Sur son
                  // propre spot on ne voit que le compteur (bouton inactif).
                  SpotButton(
                    label: widget.isMine
                        ? 'Validations ✓ $_valCount'
                        : (_validated
                            ? 'You validated ✓ $_valCount'
                            : 'Valid spot? ✓ $_valCount'),
                    variant: _validated
                        ? SpotButtonVariant.filled
                        : SpotButtonVariant.outlined,
                    onPressed: widget.isMine ? null : _toggleValidation,
                  ),
                  // Upvote du meilleur spot du prompt. Absent sur un free spot:
                  // sans prompt, il n'y a pas de concours du jour.
                  if (!m.isFree) ...[
                    const SizedBox(height: 12),
                    SpotButton(
                      label: widget.isMine
                          ? 'Upvotes ★ $_upCount'
                          : (_upvoted
                              ? 'Your pick ★ $_upCount'
                              : 'Best spot? ★ $_upCount'),
                      variant: _upvoted
                          ? SpotButtonVariant.filled
                          : SpotButtonVariant.outlined,
                      onPressed: widget.isMine ? null : _toggleUpvote,
                    ),
                  ],
                  const SizedBox(height: 12),
                  SpotButton(
                    label: 'Back to crew',
                    intent: SpotIntent.system,
                    variant: SpotButtonVariant.text,
                    onPressed:
                        _busy ? null : () => Navigator.of(context).pop(_changed),
                  ),
                  if (widget.isMine)
                    TextButton(
                      onPressed: _busy ? null : _confirmDelete,
                      child: Text(
                        'Delete spot',
                        style:
                            text.bodySmall?.copyWith(color: SpotColors.textMuted),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Les confettis partent du CTA Poke.
          Align(
            alignment: const Alignment(0, 0.72),
            child: ConfettiWidget(
              confettiController: _burst1,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 90,
              minBlastForce: 20,
              maxBlastForce: 42,
              gravity: 0.32,
              colors: _confettiColors,
            ),
          ),
          Align(
            alignment: const Alignment(0, 0.72),
            child: ConfettiWidget(
              confettiController: _burst2,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 40,
              minBlastForce: 12,
              maxBlastForce: 28,
              gravity: 0.22,
              minimumSize: const Size(6, 6),
              maximumSize: const Size(10, 10),
              colors: _confettiColors,
            ),
          ),
        ],
      ),
    );
  }

  // Encart translucide pleine largeur: pseudo en blanc + spot/selfy a l'accent.
  Widget _headerBox(TextTheme text, MemberSpot m, SpotIntent intent) {
    final accent = SpotColors.forIntent(intent);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: SpotColors.blackBrat.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(SpotRadius.image),
      ),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        children: [
          Padding(
            // Marge a droite pour ne pas passer sous le badge superpose.
            padding: const EdgeInsets.only(right: 40),
            child: Text.rich(
              TextSpan(
                text: "${m.displayName}'s ",
                style: text.titleLarge?.copyWith(color: SpotColors.pureWhite),
                children: [
                  TextSpan(
                    text: _showSelfie ? 'selfy' : 'spot',
                    style: text.titleLarge?.copyWith(color: accent),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Zigzag(color: accent),
        ],
      ),
    );
  }

  Widget _locationChip(TextTheme text, String location) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SpotColors.blackBrat.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: .min,
        children: [
          const Icon(Icons.place, size: 16, color: SpotColors.pureWhite),
          const SizedBox(width: 6),
          Text(
            location,
            style: text.bodySmall?.copyWith(color: SpotColors.pureWhite),
          ),
        ],
      ),
    );
  }

  // Le spot a passe kValidationThreshold: valide par les pairs. Lime (spot),
  // car c'est un fait de jeu sur la cible, pas quelque chose qui touche a soi.
  Widget _validatedChip(TextTheme text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SpotColors.bratLime,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: .min,
        children: [
          const Icon(Icons.check, size: 16, color: SpotColors.blackBrat),
          const SizedBox(width: 6),
          Text(
            'Validated spot',
            style: text.bodySmall?.copyWith(
              color: SpotColors.blackBrat,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // Favori: marque-page perso, coeur vert (self) quand actif.
  Widget _favButton() {
    return SizedBox(
      width: SpotSizes.buttonHeight,
      height: SpotSizes.buttonHeight,
      child: Material(
        color: SpotColors.surfaceButton,
        borderRadius: BorderRadius.circular(SpotRadius.button),
        child: InkWell(
          borderRadius: BorderRadius.circular(SpotRadius.button),
          onTap: _toggleFavorite,
          child: Icon(
            _fav ? Icons.favorite : Icons.favorite_border,
            color: _fav ? SpotColors.billiesGreen : SpotColors.pureWhite,
          ),
        ),
      ),
    );
  }

  // Incrustation tapable. Le "bord" est le fond du conteneur (padding), pour
  // qu'il ne soit jamais rogne par le clip de l'image.
  Widget _inset(String url, SpotIntent intent) {
    return GestureDetector(
      onTap: _swap,
      child: Container(
        width: 108,
        height: 138,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: SpotColors.forIntent(intent),
          borderRadius: BorderRadius.circular(20),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                const ColoredBox(color: SpotColors.surfaceDark),
          ),
        ),
      ),
    );
  }
}

const _confettiColors = [
  SpotColors.bratLime,
  SpotColors.billiesGreen,
  SpotColors.pureWhite,
];
