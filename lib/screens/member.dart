import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../config.dart';
import '../l10n/app_localizations.dart';
import '../main.dart';
import '../prompt_text.dart';
import '../theme.dart';
import '../widgets/comment_overlay.dart';
import '../widgets/round_action.dart';
import '../widgets/spot_title.dart';

// One comment, one player, one spot: the upsert in _postComment is what
// keeps that true, so this list never holds two entries with the same
// authorId. displayName travels with it because a comment can be left by
// anyone in the crew, not just the spot's own owner.
class MemberComment {
  const MemberComment({
    required this.authorId,
    required this.displayName,
    required this.text,
  });

  final String authorId;
  final String displayName;
  final String text;
}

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
    this.isFirstSpot = false,
    this.isTopSpot = false,
    this.reactionCounts = const {},
    this.myReactions = const {},
    this.comments = const [],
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
  // Facts about play at community scale, rendered as a gradient frame and a
  // badge on the tile. A spot can hold both.
  final bool isFirstSpot; // first to spot this prompt
  final bool isTopSpot; // most people reacting on this prompt
  // Emoji reaction, count of DISTINCT people who dropped it on this spot.
  final Map<String, int> reactionCounts;
  // Which emoji I personally dropped here, a player can drop more than one.
  final Set<String> myReactions;
  // One per player, the same shape as reactionCounts/myReactions: the crew's
  // comments on this spot, at most one per author.
  final List<MemberComment> comments;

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
  // Which emoji I have dropped here, and the crew total per emoji. A player
  // can drop more than one, so this is a set and a map, not a single bool.
  late final Set<String> _myReactions = {...widget.member.myReactions};
  late final Map<String, int> _reactionCounts = {
    ...widget.member.reactionCounts
  };
  bool _busy = false;
  // The bubble stack, closed by default so it never covers the photo on
  // arrival. Same on/off shape as _expanded, a separate flag because the
  // two can be open together (the rail stays reachable while reading).
  bool _showComments = false;
  late final List<MemberComment> _comments = [...widget.member.comments];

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

  // One reaction, one emoji, one player, one spot: dropping a second emoji
  // is a second row, not a swap, so each button toggles independently. No
  // RPC needed, unlike the old upvote: nothing else to pull it off, a
  // reaction never crosses spots.
  Future<void> _toggleReaction(String emoji) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final next = !_myReactions.contains(emoji);
    setState(() {
      if (next) {
        _myReactions.add(emoji);
      } else {
        _myReactions.remove(emoji);
      }
      _reactionCounts[emoji] = (_reactionCounts[emoji] ?? 0) + (next ? 1 : -1);
    });
    widget.onChanged();
    try {
      if (next) {
        await supabase.from('reactions').upsert({
          'spot_id': widget.member.id,
          'voter_id': uid,
          'emoji': emoji,
        });
      } else {
        await supabase
            .from('reactions')
            .delete()
            .eq('spot_id', widget.member.id)
            .eq('voter_id', uid)
            .eq('emoji', emoji);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (next) {
          _myReactions.remove(emoji);
        } else {
          _myReactions.add(emoji);
        }
        _reactionCounts[emoji] =
            (_reactionCounts[emoji] ?? 0) + (next ? -1 : 1);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(
              content: Text(
                  AppLocalizations.of(context)!.memberReactionFailed('$e'))));
    }
  }

  // One comment per player per spot: the upsert overwrites my previous text
  // instead of adding a second row, same primary key shape as reactions'
  // (spot_id, voter_id, emoji). The wordlist and the 120 cap are both
  // already checked by CommentOverlay before this runs; the two CHECK
  // constraints in the migration are the backstop for anything that reaches
  // the table some other way.
  Future<void> _postComment(String text) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final l10n = AppLocalizations.of(context)!;
    final previous = [..._comments];
    setState(() {
      _comments.removeWhere((c) => c.authorId == uid);
      // displayName is never read on my own bubble, CommentOverlay only
      // shows it on everyone else's, so a placeholder here is enough until
      // the next reload fills in the real one.
      _comments.add(MemberComment(authorId: uid, displayName: '', text: text));
    });
    widget.onChanged();
    try {
      await supabase.from('comments').upsert({
        'spot_id': widget.member.id,
        'author_id': uid,
        'text': text,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _comments
          ..clear()
          ..addAll(previous);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(
              content: Text(l10n.memberCommentPostFailed('$e'))));
    }
  }

  // Author-only: no crew-wide moderation control, this is a small closed
  // friend circle, SPEC.md section 4.
  Future<void> _deleteComment() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final l10n = AppLocalizations.of(context)!;
    final previous = [..._comments];
    setState(() => _comments.removeWhere((c) => c.authorId == uid));
    widget.onChanged();
    try {
      await supabase
          .from('comments')
          .delete()
          .eq('spot_id', widget.member.id)
          .eq('author_id', uid);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _comments
          ..clear()
          ..addAll(previous);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(
              content: Text(l10n.memberCommentDeleteFailed('$e'))));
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
                  // icon rail: the icon carries MY reactions, the chips carry
                  // the crew total, one per emoji that has at least one.
                  if (m.location != null || _reactionCounts.values.any((c) => c > 0)) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (m.location != null) _locationChip(text, m.location!),
                        for (final emoji in kReactionEmoji)
                          if ((_reactionCounts[emoji] ?? 0) > 0)
                            _reactionChip(text, emoji, _reactionCounts[emoji]!),
                      ],
                    ),
                  ],
                  // The bubble stack fills the same space a Spacer holds
                  // open the rest of the time, no scrim behind it: the
                  // photo is the point of this screen and stays fully
                  // visible through every bubble, DESIGN.md.
                  if (_showComments)
                    Expanded(
                      child: CommentOverlay(
                        comments: _comments,
                        myId: supabase.auth.currentUser?.id,
                        busy: _busy,
                        onPost: _postComment,
                        onDelete: _deleteComment,
                        onClose: () => setState(() => _showComments = false),
                      ),
                    )
                  else
                    const Spacer(),
                  // Inset on the left, action rail on the right, both
                  // sitting on the bottom edge ("Sammy's spot" mockup). Gone
                  // while the thread is open: the typing bar owns the
                  // bottom edge then, as in a chat app.
                  if (!_showComments)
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

  // The rail button label is the phrase the mockup gives each emoji, not a
  // literal "React with X", see the ARB descriptions.
  String _reactionLabel(AppLocalizations l10n, String emoji) => switch (emoji) {
        '🔥' => l10n.memberActionReactFire,
        '😍' => l10n.memberActionReactHeart,
        '😂' => l10n.memberActionReactLaugh,
        _ => emoji,
      };

  // The crew total for one emoji. Neutral, same as the location chip: this
  // is a running count for everyone to read, not a fact singling out the
  // spot the way the top spot badge does.
  Widget _reactionChip(TextTheme text, String emoji, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SpotColors.blackBrat.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: .min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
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
      // One trigger that bursts open into an arc of reactions, replacing the
      // three round buttons that used to sit out permanently, see
      // _ReactionArc below. Never on your own spot, same rule as before.
      // Not wrapped in grow(): it carries no label of its own to animate a
      // width change for, the arc handles its own motion end to end.
      _ReactionArc(
        emojis: kReactionEmoji,
        activeReactions: _myReactions,
        accent: accent,
        enabled: !widget.isMine,
        triggerLabel: l10n.memberActionReact,
        labelFor: (emoji) => _reactionLabel(l10n, emoji),
        onReact: _toggleReaction,
      ),
      // Opens the bubble stack over the photo, on my own spot or anyone
      // else's: unlike reactions, commenting on your own spot is allowed.
      // The count rides the label, same as every other rail button's text.
      grow(RoundAction(
        icon: Icons.chat_bubble_outline,
        semanticLabel: l10n.memberActionComments,
        label: _expanded
            ? '${l10n.memberActionComments} (${_comments.length})'
            : null,
        onTap: () => setState(() => _showComments = !_showComments),
        activeColor: _showComments ? accent : null,
        fillWhenActive: true,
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

// One trigger that bursts open into an arc of reaction choices, the
// Facebook/Messenger reaction-picker pattern, replacing three round buttons
// that used to sit out on the rail permanently. Stays local to this screen
// rather than moving beside RoundAction in round_action.dart: nowhere else
// in the app puts an interactive rail over a full-screen photo, feed and
// favorites only ever show reaction COUNTS on a tile (read-only, no tap). If
// a second screen ever needs the same picker, that is the moment to move
// it, the same reasoning round_action.dart's own header gives for RoundAction.
class _ReactionArc extends StatefulWidget {
  const _ReactionArc({
    required this.emojis,
    required this.activeReactions,
    required this.accent,
    required this.enabled,
    required this.triggerLabel,
    required this.labelFor,
    required this.onReact,
  });

  final List<String> emojis;
  // Which of `emojis` I have already dropped here. The three separate
  // buttons used to carry this as a permanent tint each; collapsed into one
  // trigger, that fact would otherwise disappear until the arc is opened.
  final Set<String> activeReactions;
  final Color accent;
  // False on my own spot. The trigger still renders, faded rather than
  // hidden, RoundAction's own convention: an action you cannot take has to
  // stay legible as an action that exists.
  final bool enabled;
  final String triggerLabel;
  final String Function(String emoji) labelFor;
  final ValueChanged<String> onReact;

  @override
  State<_ReactionArc> createState() => _ReactionArcState();
}

class _ReactionArcState extends State<_ReactionArc>
    with TickerProviderStateMixin {
  // Opening and closing share this ONE controller and therefore the same
  // duration and the same curve, forward or in reverse. The old rail's
  // abrupt-close feeling came from a label vanishing the instant a boolean
  // flipped while only the container's width kept easing on a clock of its
  // own, member.dart's grow(). Nothing here is removed from the tree on a
  // boolean: every icon's position, scale and opacity are read straight off
  // this controller's value, whichever way it is currently running.
  late final AnimationController _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  bool _isOpen = false;

  // The landing confirmation plays on a second, short-lived clock of its
  // own: it fires once per tap and must not restart or stretch the arc's
  // own open motion.
  AnimationController? _landing;
  int _landedIndex = -1;

  // The arc items cannot live in the trigger's own 56 point box: a
  // RenderBox gates hitTestChildren on ITS OWN size before it ever looks at
  // an overflowing child (verified against Flutter's own source, not
  // guessed), so Clip.none only ever changed what PAINTS outside that box,
  // never what gets TAPPED, and every item beyond the trigger sat there
  // dead to touch. This link plus the Overlay below are what make the
  // burst itself receive taps rather than only its trigger.
  final LayerLink _link = LayerLink();
  OverlayEntry? _entry;

  // Anything below this is as tight as three reactions sit today. Growing
  // past it is what lets a fourth or fifth reaction arrive later without
  // touching this number, see _radius.
  static const double _minRadius = 72;
  // Due left to due up, a quarter turn. The rail's "back" button sits right
  // below this slot and the open photo runs on above it, so the arc opens
  // the one way that neither fights a neighbour nor gets painted over by
  // one: everything the arc draws lands above or level with the trigger,
  // never below it.
  static const double _spanDegrees = 90;
  // Fraction of the open duration each later icon waits before its own
  // entrance starts, the "slight stagger".
  static const double _staggerStep = 0.12;
  // The Overlay box the arc is positioned inside, anchored by its
  // bottom-right corner offset (_followerPad, _followerPad) from the
  // trigger's centre. Generous on purpose: it has to clear the full radius
  // a five-reaction arc would need (see _radius) plus half an icon and a
  // ghost's drift on every side, comfortably, not just for three today.
  static const double _followerBox = 320;
  static const double _followerPad = 64;

  @override
  void dispose() {
    if (_entry?.mounted ?? false) _entry!.remove();
    _open.dispose();
    _landing?.dispose();
    super.dispose();
  }

  void _toggleOpen() {
    _entry ??= OverlayEntry(builder: (_) => _follower());
    if (!_entry!.mounted) Overlay.of(context).insert(_entry!);
    setState(() => _isOpen = !_isOpen);
    // The entry lives outside this State's own subtree, so setState alone
    // never rebuilds it; the animated items still tick fine on their own
    // clock either way, but the IgnorePointer guarding them is a plain bool
    // read once at build time; without this it would still ignore its
    // FIRST value forever, wrong on the second open.
    _entry!.markNeedsBuild();
    if (_isOpen) {
      _open.forward();
    } else {
      _open.reverse();
    }
  }

  // A drop: the toggle itself is unchanged _toggleReaction plumbing, plus
  // the physical confirmation session 10 asks for. The arc folds itself
  // away on a short delay of its own rather than racing the landing to the
  // eye, so the drop is seen and felt first, done when in V2.md session 10.
  void _drop(int index, String emoji) {
    widget.onReact(emoji);
    HapticFeedback.lightImpact();
    _landing?.dispose();
    final landing = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    )..forward();
    setState(() {
      _landing = landing;
      _landedIndex = index;
    });
    // See _toggleOpen: the entry does not rebuild on its own just because
    // this State did.
    _entry?.markNeedsBuild();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!mounted || _landing != landing) return;
      setState(() => _isOpen = false);
      _entry?.markNeedsBuild();
      _open.reverse();
    });
  }

  // Angle for item `index` of `count`, standard maths convention (0 is due
  // right, increasing anticlockwise). Spread evenly across _spanDegrees,
  // centred so a single reaction would sit due left.
  static double _angle(int index, int count) {
    if (count <= 1) return math.pi;
    final span = _spanDegrees * math.pi / 180;
    final step = span / (count - 1);
    return math.pi - step * index;
  }

  // Grows with the count so five reactions land no closer together than
  // three do today: an arc buys that headroom by spending more RADIUS,
  // never by spending the vertical room the rows above and below this slot
  // do not have.
  static double _radius(int count) {
    if (count <= 1) return _minRadius;
    final span = _spanDegrees * math.pi / 180;
    final step = span / (count - 1);
    const minChord = SpotSizes.iconButton + 10;
    return math.max(_minRadius, (minChord / 2) / math.sin(step / 2));
  }

  // One or two small copies drifting outward and fading, the physical
  // confirmation a drop landed. Two rather than one so it reads as a burst
  // and not a single glitch; more would crowd a 56 point button.
  static List<Widget> _ghosts(String emoji, AnimationController landing) {
    const offsets = [Offset(-14, -30), Offset(18, -26)];
    return [
      for (final o in offsets)
        Opacity(
          opacity: (1 - landing.value).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: o * landing.value,
            child: Text(emoji, style: const TextStyle(fontSize: 14)),
          ),
        ),
    ];
  }

  Widget _arcItem(int index, int count, double radius) {
    final emoji = widget.emojis[index];
    final angle = _angle(index, count);
    final staggerStart = (index * _staggerStep).clamp(0.0, 0.85);
    final entrance = CurvedAnimation(
      parent: _open,
      curve: Interval(staggerStart, 1, curve: Curves.easeOutBack),
    );
    final landing = (_landing != null && _landedIndex == index)
        ? _landing
        : null;

    final button = RoundAction(
      emoji: emoji,
      semanticLabel: widget.labelFor(emoji),
      activeColor: widget.activeReactions.contains(emoji) ? widget.accent : null,
      onTap: () => _drop(index, emoji),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([entrance, ?landing]),
      builder: (context, child) {
        // Unclamped: easeOutBack briefly pushes this past 1, the burst's
        // own overshoot on the way out and, played backwards, on the way
        // in when the arc closes.
        final raw = entrance.value;
        final bump =
            landing == null ? 1.0 : 1 + 0.55 * math.sin(landing.value * math.pi);
        // -sin, not sin: `_angle` is standard maths convention (y up),
        // screen coordinates grow downward, so the vertical component has
        // to flip or "due up" draws due down, straight at the back button
        // this arc is built to clear.
        final dx = math.cos(angle) * radius * raw;
        final dy = -math.sin(angle) * radius * raw;
        const half = SpotSizes.iconButton / 2;
        return Positioned(
          left: _followerBox - _followerPad - half + dx,
          top: _followerBox - _followerPad - half + dy,
          width: SpotSizes.iconButton,
          height: SpotSizes.iconButton,
          child: Opacity(
            opacity: raw.clamp(0.0, 1.0),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (landing != null) ..._ghosts(emoji, landing),
                // The icon grows past its resting size then settles back,
                // separate from the ghosts so only the icon itself pops.
                Transform.scale(scale: raw * bump, child: child),
              ],
            ),
          ),
        );
      },
      child: button,
    );
  }

  // The arc itself, positioned in the app's Overlay rather than under the
  // trigger: see the LayerLink comment above for why it has to live here to
  // be tappable at all. CompositedTransformFollower keeps it locked to the
  // trigger's on-screen position through swipes and rotation without this
  // widget ever measuring anything by hand.
  Widget _follower() {
    final count = widget.emojis.length;
    final radius = _radius(count);
    return IgnorePointer(
      ignoring: !_isOpen,
      child: CompositedTransformFollower(
        link: _link,
        targetAnchor: Alignment.center,
        // topLeft, not bottomRight: RenderFollowerLayer positions itself as
        // leaderAnchor.alongSize(leaderSize) - followerAnchor.alongSize(size)
        // + offset, and "size" there is the FOLLOWER's OWN reported size.
        // The Overlay hands every entry TIGHT full-screen constraints, and
        // BoxConstraints.constrain() always wins a tight bound regardless of
        // any shrink-wrap trick further down, so that size is the SCREEN's,
        // not this box's 320, no matter how the child beneath is built.
        // Alignment.topLeft is the one anchor whose alongSize() is always
        // (0,0), the only way to make the maths stop depending on a size
        // that is silently wrong. The real (followerBox - pad) shift moves
        // into `offset` instead, computed by hand below.
        followerAnchor: Alignment.topLeft,
        offset: const Offset(
          -(_followerBox - _followerPad),
          -(_followerBox - _followerPad),
        ),
        child: Align(
          alignment: Alignment.topLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: SizedBox(
            width: _followerBox,
            height: _followerBox,
            child: Stack(
              children: [
                for (var i = 0; i < count; i++) _arcItem(i, count, radius),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reacted = widget.activeReactions.isNotEmpty;
    return CompositedTransformTarget(
      link: _link,
      child: RoundAction(
        icon: Icons.add_reaction_outlined,
        semanticLabel: widget.triggerLabel,
        activeColor: reacted ? widget.accent : null,
        fillWhenActive: true,
        onTap: widget.enabled ? _toggleOpen : null,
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
