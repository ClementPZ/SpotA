import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../config.dart';
import '../l10n/app_localizations.dart';
import '../main.dart';
import '../prompt_text.dart';
import '../theme.dart';
import '../widgets/round_action.dart';
import '../widgets/spot_title.dart';

// One crew spot: signed photos from the private bucket, plus what the feed
// needs (day and prompt text), what deletion needs (bucket paths), and what
// identity needs (a stable member colour keyed on playerId).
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
  final String spotPath; // bucket path, required to delete
  final String? selfieUrl; // absent when the player skipped the selfie
  final String? selfiePath;
  final String? location;
  final String promptDate; // yyyy-MM-dd, how the feed groups by day
  final String promptText;
  final bool isFree; // free capture, outside today's prompt
  final int validationCount; // crew votes saying "yes, that is it"
  final bool validatedByMe;
  // Facts about play at community scale, rendered as a gradient frame and a
  // badge on the tile. A spot can hold both.
  final bool isFirstSpot; // first to spot this prompt
  final bool isTopSpot; // most upvoted on this prompt
  final int upvoteCount;
  final bool upvotedByMe;

  // The spot cleared the peer validation threshold. Not to be confused with
  // validatedByMe, which is only MY vote.
  bool get isValidated => validationCount >= kValidationThreshold;

  // Only one frame is possible, and the trophy outranks the speed record.
  // Both badges still show, see SpotTile.
  SpotDistinction get distinction => isTopSpot
      ? SpotDistinction.topSpot
      : (isFirstSpot ? SpotDistinction.firstSpot : SpotDistinction.none);
}

// The pager. Swipe left for the next spot, right for the previous one, in
// the order the calling page lists them: newest first, days descending, so
// the swipe follows the grid you tapped. It pages across what the caller
// already loaded and never fetches more, so it stops at both ends.
// It owns the one thing that outlives a single spot: whether anything
// changed, popped once for the whole session so the caller reloads once.
class MemberSpotScreen extends StatefulWidget {
  const MemberSpotScreen({
    super.key,
    required this.spots,
    required this.initialIndex,
    required this.uid,
    required this.favorites,
  });

  final List<MemberSpot> spots;
  final int initialIndex;
  // The player, to tell my own spots from everyone else's.
  final String? uid;
  // The spot ids I have favourited, read once per page.
  final Set<String> favorites;

  @override
  State<MemberSpotScreen> createState() => _MemberSpotScreenState();
}

// What the pager holds. A day card opens every group of spots sharing a
// promptDate, so scrolling into a day announces its dare before showing
// anybody's answer to it.
sealed class _Page {
  const _Page();
}

class _DayPage extends _Page {
  const _DayPage(this.date, this.dare);
  final String date;
  // Empty when the day holds nothing but free spots, which carry no dare.
  final String dare;
}

class _SpotPage extends _Page {
  const _SpotPage(this.spot);
  final MemberSpot spot;
}

class _MemberSpotScreenState extends State<MemberSpotScreen> {
  late final List<_Page> _built = _paginate(widget.spots);
  late final PageController _pages =
      PageController(initialPage: _pageOf(widget.initialIndex));
  // A favourite, a validation or a deletion, anywhere in the session.
  bool _changed = false;
  // Spot or selfy, for the WHOLE pager. It lived in the page child until
  // 9 Sep, which Flutter rebuilds on every swipe, so the view you picked was
  // lost the moment you moved to the next spot.
  bool _showSelfie = false;

  // The spots arrive grouped by day, newest first, so a card is due in front
  // of the first spot and wherever promptDate changes.
  static List<_Page> _paginate(List<MemberSpot> spots) {
    final pages = <_Page>[];
    for (var i = 0; i < spots.length; i++) {
      final s = spots[i];
      if (i == 0 || s.promptDate != spots[i - 1].promptDate) {
        pages.add(_DayPage(s.promptDate, _dareOfDay(spots, i)));
      }
      pages.add(_SpotPage(s));
    }
    return pages;
  }

  // The day's dare, read off the first spot of the group that answers one. A
  // group can open on free spots, exactly as the crew page's section label
  // has to allow for.
  static String _dareOfDay(List<MemberSpot> spots, int start) {
    final date = spots[start].promptDate;
    for (var i = start; i < spots.length && spots[i].promptDate == date; i++) {
      if (!spots[i].isFree) return spots[i].promptText;
    }
    return '';
  }

  // The caller indexes its own list of spots, the pager holds cards too, so
  // the tapped spot has to open rather than the card in front of it.
  int _pageOf(int spotIndex) {
    var seen = -1;
    for (var i = 0; i < _built.length; i++) {
      if (_built[i] is! _SpotPage) continue;
      seen++;
      if (seen == spotIndex) return i;
    }
    return 0;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop(_changed);

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: _pages,
      itemCount: _built.length,
      itemBuilder: (_, i) {
        final page = _built[i];
        return switch (page) {
          _DayPage p => _DayCard(date: p.date, dare: p.dare, onClose: _close),
          _SpotPage p => _MemberSpotView(
              // Keyed on the spot. Without it Flutter reuses one State down
              // the pager and the votes of the spot you left show on the
              // next one.
              key: ValueKey(p.spot.id),
              member: p.spot,
              isMine: p.spot.playerId == widget.uid,
              isFavorite: widget.favorites.contains(p.spot.id),
              showSelfie: _showSelfie,
              onSwap: () => setState(() => _showSelfie = !_showSelfie),
              onChanged: () => _changed = true,
              onClose: _close,
            ),
        };
      },
    );
  }
}

// One spot, full screen ("Sammy's spot" / "Sammy's selfy" mockups): one photo
// large, the other inset, and a tap swaps them. The display name carries the
// member colour. A favourite is a private bookmark. Your own spot can be
// deleted, row and files together.
// The selfy view turns EVERYTHING lime (title, zigzag, brand badge, icons)
// while the spot view stays violet: the screen takes the colour of whatever
// is showing.
class _MemberSpotView extends StatefulWidget {
  const _MemberSpotView({
    super.key,
    required this.member,
    required this.isMine,
    required this.isFavorite,
    required this.showSelfie,
    required this.onSwap,
    required this.onChanged,
    required this.onClose,
  });

  final MemberSpot member;
  final bool isMine;
  final bool isFavorite;
  // Held by the pager so it survives a swipe, see _MemberSpotScreenState.
  final bool showSelfie;
  final VoidCallback onSwap;
  // Something worth a reload happened. Held by the pager rather than the
  // page, so the caller reloads once on the way out instead of per spot.
  final VoidCallback onChanged;
  final VoidCallback onClose;

  @override
  State<_MemberSpotView> createState() => _MemberSpotViewState();
}

class _MemberSpotViewState extends State<_MemberSpotView> {
  // Gap between two rail icons, measured off the mockup.
  static const double _railGap = 24;

  // The mode is shared across the pager now, so it can arrive on a spot whose
  // owner skipped the selfie. That page falls back to the target photo on its
  // own, without touching the mode the rest of the pager carries. Before this
  // the mode reset on every swipe, so the `!` on selfieUrl below could not be
  // reached; shared, it could.
  bool get _showSelfie =>
      widget.showSelfie && widget.member.selfieUrl != null;
  // The rail's two states. Closed it is four icons and nothing else, which is
  // what keeps a full-screen photo full-screen; open it names every one of
  // them and reveals delete on my own spots.
  bool _expanded = false;
  late bool _fav = widget.isFavorite;
  late bool _validated = widget.member.validatedByMe; // MY vote
  late int _valCount = widget.member.validationCount;
  // Where the spot stands with the crew, distinct from my own vote.
  bool get _isValidated => _valCount >= kValidationThreshold;
  late bool _upvoted = widget.member.upvotedByMe;
  late int _upCount = widget.member.upvoteCount;
  bool _busy = false;

  void _swap() => widget.onSwap();

  Future<void> _toggleFavorite() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final next = !_fav;
    setState(() => _fav = next);
    widget.onChanged();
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
          .showSnackBar(SnackBar(
              content: Text(
                  AppLocalizations.of(context)!.memberFavoriteFailed('$e'))));
    }
  }

  // Peer validation, answering "is this really today's prompt?". One vote
  // per player per spot, and never on your own.
  Future<void> _toggleValidation() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final next = !_validated;
    setState(() {
      _validated = next;
      _valCount += next ? 1 : -1;
    });
    widget.onChanged();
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
          .showSnackBar(SnackBar(
              content: Text(
                  AppLocalizations.of(context)!.memberValidationFailed('$e'))));
    }
  }

  // The "best spot of the day" upvote: ONE per player per prompt. Casting
  // it here therefore pulls it off whichever spot held it before, which is
  // why this goes through the atomic set_upvote RPC and not a plain insert.
  Future<void> _toggleUpvote() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final next = !_upvoted;
    setState(() {
      _upvoted = next;
      _upCount += next ? 1 : -1;
    });
    widget.onChanged();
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
          .showSnackBar(SnackBar(
              content: Text(
                  AppLocalizations.of(context)!.memberUpvoteFailed('$e'))));
    }
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.memberDeleteTitle),
        content: Text(AppLocalizations.of(context)!.memberDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppLocalizations.of(context)!.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppLocalizations.of(context)!.commonDelete),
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
          .showSnackBar(SnackBar(
              content: Text(
                  AppLocalizations.of(context)!.memberDeleteFailed('$e'))));
      return;
    }
    if (!mounted) return;
    // Out of the pager rather than on to the next spot: the page under you
    // no longer exists. The caller reloads, the row and its files are gone.
    widget.onChanged();
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final m = widget.member;
    // The large photo and the inset, swappable.
    final bigUrl = _showSelfie ? m.selfieUrl! : m.spotUrl;
    final insetUrl = _showSelfie ? m.spotUrl : m.selfieUrl;
    // The screen takes the colour of whatever it shows large.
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
                  // The badge on its own line above the panel, right aligned.
                  // Overlaid on the panel it read as part of the title block.
                  // It follows the screen colour: the lime variant on the
                  // selfy view, violet otherwise.
                  Align(
                    alignment: Alignment.centerRight,
                    child: SvgPicture.asset(
                      _showSelfie
                          ? 'assets/brand/spot_a_lime.svg'
                          : 'assets/brand/spot_a_default.svg',
                      width: 36,
                      height: 36,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _headerBox(text, m, intent),
                  // The counters moved up here once the CTA row became an
                  // icon rail: the icon carries MY vote, the chip carries the
                  // crew total.
                  if (m.location != null || _valCount > 0 || _upCount > 0) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (m.location != null) _locationChip(text, m.location!),
                        // Threshold cleared, the crew has validated it.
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
                  // Inset on the left, action rail on the right, both
                  // sitting on the bottom edge ("Sammy's spot" mockup).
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

  // Translucent full-width panel: name in white, spot/selfy in the accent.
  Widget _headerBox(TextTheme text, MemberSpot m, SpotIntent intent) {
    final accent = SpotColors.forIntent(intent);
    final l10n = AppLocalizations.of(context)!;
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
            // No margin reserved for the badge any more, it sits above the
            // panel, so the title runs the full width.
            padding: EdgeInsets.zero,
            child: Text.rich(
              TextSpan(
                children: spotSpans(
                  _showSelfie
                      ? l10n.memberSelfieTitle(m.displayName)
                      : l10n.memberSpotTitle(m.displayName),
                  base: text.titleLarge?.copyWith(color: SpotColors.pureWhite),
                  accent: text.titleLarge?.copyWith(color: accent),
                ),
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

  // The spot cleared kValidationThreshold, so the crew validated it. Violet,
  // because this is a fact about the target, not about you.
  Widget _validatedChip(TextTheme text, int count) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SpotColors.electricViolet,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: .min,
        children: [
          const Icon(Icons.check, size: 16, color: SpotColors.blackBrat),
          const SizedBox(width: 6),
          Text(
            l10n.memberValidated(count),
            style: text.bodySmall?.copyWith(
              color: SpotColors.blackBrat,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // The crew total while the threshold is still out of reach. Neutral on
  // purpose: this is a running count, not yet a fact about play. The violet
  // chip is.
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

  // Vertical action rail, pinned bottom right. Bottom to top: back, validate,
  // upvote, more. That order is the mockup's and it puts the two most used
  // controls, leaving and validating, under the thumb.
  //
  // Delete left the rail. It used to sit permanently at the top on my own
  // spots, one mis-tap from a photo and a row that do not come back, on the
  // screen a player scrolls through fastest. It now lives behind More, which
  // is also what the labels come out of: a rail of bare icons is quick once
  // you know it and unreadable the first day, so the names are one tap away
  // rather than absent or permanent.
  Widget _actionRail(MemberSpot m, SpotIntent intent) {
    final accent = SpotColors.forIntent(intent);
    final l10n = AppLocalizations.of(context)!;

    // Every entry animates its own width so the pills grow leftwards out of
    // the circles, pinned to the right edge, rather than the column jumping
    // to a new layout.
    Widget grow(Widget child) => AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.centerRight,
          child: child,
        );

    final rows = <Widget>[
      // More, plus the delete it reveals. Delete carries no label: it sits
      // beside the button that just opened the rail, and a red-handed action
      // wearing a helper label reads as an invitation.
      grow(Row(
        mainAxisSize: .min,
        children: [
          if (_expanded && widget.isMine) ...[
            RoundAction(
              icon: Icons.delete_outline,
              semanticLabel: l10n.memberActionDelete,
              onTap: _busy ? null : _confirmDelete,
            ),
            const SizedBox(width: 12),
          ],
          RoundAction(
            icon: Icons.more_vert,
            semanticLabel: l10n.memberActionMore,
            iconTurns: _expanded ? -0.25 : 0,
            onTap: () => setState(() => _expanded = !_expanded),
          ),
        ],
      )),
      // The private bookmark, off behind kFavoritesEnabled. It wore the heart
      // until 23 Aug, when the heart became the upvote; on the day the flag
      // comes back it needs an icon of its own and the bookmark is it.
      if (kFavoritesEnabled)
        grow(RoundAction(
          icon: _fav ? Icons.bookmark : Icons.bookmark_border,
          semanticLabel: l10n.feedFavorites,
          label: _expanded ? l10n.feedFavorites : null,
          onTap: _toggleFavorite,
          activeColor: _fav ? SpotColors.bratLime : null,
        )),
      // Upvote for the best spot on this prompt. Gone on a free spot: with
      // no prompt there is no contest to win.
      if (!m.isFree)
        grow(RoundAction(
          icon: _upvoted ? Icons.favorite : Icons.favorite_border,
          semanticLabel: l10n.memberActionUpvote,
          label: _expanded ? l10n.memberActionUpvote : null,
          onTap: widget.isMine ? null : _toggleUpvote,
          activeColor: _upvoted ? accent : null,
        )),
      grow(RoundAction(
        icon: Icons.check,
        semanticLabel: l10n.memberActionValidate,
        label: _expanded ? l10n.memberActionValidate : null,
        onTap: widget.isMine ? null : _toggleValidation,
        activeColor: _validated ? accent : null,
      )),
      grow(RoundAction(
        icon: Icons.arrow_back,
        semanticLabel: l10n.memberActionBack,
        label: _expanded ? l10n.memberActionBack : null,
        onTap: _busy ? null : widget.onClose,
      )),
    ];

    return Column(
      mainAxisSize: .min,
      // Pinned right, which is what makes the pills open leftwards over the
      // photo instead of pushing the rail off the screen.
      crossAxisAlignment: .end,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: _railGap),
          rows[i],
        ],
      ],
    );
  }

  // Tappable inset. Its "border" is the container background showing
  // through the padding, so the image clip can never eat it.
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

// The card that opens a day inside the pager: the crew page's section heading
// given a full screen. The day, then that day's dare rendered the way Today
// renders it, first word in violet, because it is the same dare.
//
// One in front of every group, the first included. Going forward it announces
// the day you are entering, the pager running newest first; going back it
// reads as the title card of the day you are leaving. It carries a Back of
// its own so a card is never a page with no way out.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.date,
    required this.dare,
    required this.onClose,
  });

  final String date;
  final String dare;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    // A day holding nothing but free spots has no dare to announce.
    final title = dare.isEmpty ? l10n.commonFreestyle : dare;
    final space = title.indexOf(' ');
    final lead = space == -1 ? title : title.substring(0, space + 1);
    final rest = space == -1 ? '' : title.substring(space + 1);

    return Scaffold(
      backgroundColor: SpotColors.surfaceDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SpotSizes.screenPadH,
            vertical: SpotSizes.screenPadV,
          ),
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: SvgPicture.asset(
                  'assets/brand/spot_a_default.svg',
                  width: 36,
                  height: 36,
                ),
              ),
              const Spacer(),
              Text(
                dayLabel(date, l10n.feedToday),
                style: text.titleLarge?.copyWith(color: SpotColors.pureWhite),
              ),
              const SizedBox(height: 6),
              const Zigzag(),
              const SizedBox(height: 16),
              SpotTitle(lead: lead, rest: rest),
              const Spacer(),
              Align(
                alignment: Alignment.centerRight,
                child: RoundAction(
                  icon: Icons.arrow_back,
                  semanticLabel: l10n.memberActionBack,
                  onTap: onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
