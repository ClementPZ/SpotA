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
// membre. Favori = marque-page perso. Un spot a soi peut etre supprime
// (ligne + fichiers).
// La vue selfy passe TOUT l'ecran en vert (titre, zigzag, badge de marque et
// CTA), la vue spot reste lime: l'ecran prend la couleur de ce qu'il montre.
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
  // Ecart entre deux icones du rail, mesure sur la maquette.
  static const double _railGap = 24;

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
                        // Le badge suit la couleur de l'ecran: version verte
                        // sur la vue selfy, version lime par defaut.
                        child: SvgPicture.asset(
                          _showSelfie
                              ? 'assets/brand/spot_a_green.svg'
                              : 'assets/brand/spot_a_default.svg',
                          width: 36,
                          height: 36,
                        ),
                      ),
                    ],
                  ),
                  // Les compteurs vivent ici depuis que la ligne de CTA est
                  // devenue un rail d'icones: l'icone porte MON vote, le chip
                  // porte le total de la crew.
                  if (m.location != null || _valCount > 0 || _upCount > 0) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (m.location != null) _locationChip(text, m.location!),
                        // Seuil atteint: le spot est valide par les pairs.
                        if (_isValidated)
                          _validatedChip(text, _valCount)
                        else if (_valCount > 0)
                          _countChip(text, Icons.check, _valCount),
                        if (!m.isFree && _upCount > 0)
                          _countChip(text, Icons.star, _upCount),
                      ],
                    ),
                  ],
                  const Spacer(),
                  // Incrustation a gauche, rail d'actions a droite, tous deux
                  // cales sur le bas de l'ecran (maquette "Sammy's spot").
                  Row(
                    crossAxisAlignment: .end,
                    children: [
                      if (insetUrl != null) _inset(insetUrl, insetIntent),
                      const Spacer(),
                      _actionRail(m, intent),
                    ],
                  ),
                ],
              ),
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
  Widget _validatedChip(TextTheme text, int count) {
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
            'Validated spot · $count',
            style: text.bodySmall?.copyWith(
              color: SpotColors.blackBrat,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // Total de la crew, en attendant le seuil. Neutre: c'est un compteur, pas
  // encore un fait de jeu (le chip lime, lui, l'est).
  Widget _countChip(TextTheme text, IconData icon, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SpotColors.blackBrat.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: .min,
        children: [
          Icon(icon, size: 16, color: SpotColors.pureWhite),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: text.bodySmall?.copyWith(color: SpotColors.pureWhite),
          ),
        ],
      ),
    );
  }

  // Rail d'actions vertical, cale en bas a droite. L'ordre vient de la
  // maquette: supprimer, favori, upvote, validation, retour.
  Widget _actionRail(MemberSpot m, SpotIntent intent) {
    final accent = SpotColors.forIntent(intent);
    final buttons = <Widget>[
      // Supprimer n'existe que sur son propre spot, d'ou le rail a 4 icones
      // pour tous les autres.
      if (widget.isMine)
        _railButton(
          icon: Icons.cancel_outlined,
          onTap: _busy ? null : _confirmDelete,
        ),
      _railButton(
        icon: _fav ? Icons.favorite : Icons.favorite_border,
        onTap: _toggleFavorite,
        activeColor: _fav ? SpotColors.billiesGreen : null,
      ),
      // Upvote du meilleur spot du prompt. Absent sur un free spot: sans
      // prompt, il n'y a pas de concours du jour.
      if (!m.isFree)
        _railButton(
          icon: Icons.stars,
          onTap: widget.isMine ? null : _toggleUpvote,
          activeColor: _upvoted ? accent : null,
        ),
      _railButton(
        icon: Icons.check,
        onTap: widget.isMine ? null : _toggleValidation,
        activeColor: _validated ? accent : null,
      ),
      _railButton(
        icon: Icons.arrow_back,
        onTap: _busy ? null : () => Navigator.of(context).pop(_changed),
      ),
    ];

    return Column(
      mainAxisSize: .min,
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(height: _railGap),
          buttons[i],
        ],
      ],
    );
  }

  // Carre translucide: on doit deviner la photo derriere, le rail ne masque
  // pas le spot. L'icone porte l'etat, MON vote passe a l'accent de l'ecran,
  // une action interdite (mon propre spot) s'efface au lieu de disparaitre.
  Widget _railButton({
    required IconData icon,
    required VoidCallback? onTap,
    Color? activeColor,
  }) {
    return SizedBox(
      width: SpotSizes.buttonHeight,
      height: SpotSizes.buttonHeight,
      child: Material(
        color: SpotColors.blackBrat.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(SpotRadius.button),
        child: InkWell(
          borderRadius: BorderRadius.circular(SpotRadius.button),
          onTap: onTap,
          child: Icon(
            icon,
            color: onTap == null
                ? SpotColors.textFaint
                : (activeColor ?? SpotColors.pureWhite),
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
