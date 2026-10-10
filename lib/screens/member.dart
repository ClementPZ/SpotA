import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show consolidateHttpClientResponseBytes;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../l10n/app_localizations.dart';
import '../main.dart';
import '../prompt_text.dart';
import '../theme.dart';
import '../widgets/comment_overlay.dart';

// One comment on a spot. A player can leave as many as they like since the
// comments_unlimited migration of 9 Oct 2026, so the list can hold several
// entries with the same authorId. displayName travels with it because a
// comment can be left by anyone in the crew, not just the spot's own owner.
class MemberComment {
  const MemberComment({
    this.id,
    required this.authorId,
    required this.displayName,
    required this.text,
    this.createdAt,
  });

  // One row of the comments embed, as the crew page and the Favourites
  // album both select it.
  factory MemberComment.fromRow(Map row, {required String fallbackName}) {
    final created = row['created_at'] as String?;
    return MemberComment(
      id: row['id'] as String?,
      authorId: row['author_id'] as String,
      displayName:
          (row['players'] as Map?)?['display_name'] as String? ?? fallbackName,
      text: row['text'] as String,
      createdAt: created == null ? null : DateTime.tryParse(created)?.toLocal(),
    );
  }

  // The embed comes back in no promised order, a thread reads oldest first.
  static List<MemberComment> listFrom(
    List? rows, {
    required String fallbackName,
  }) {
    final comments = [
      for (final row in rows ?? const [])
        MemberComment.fromRow(row as Map, fallbackName: fallbackName),
    ];
    comments.sort((a, b) {
      final ta = a.createdAt, tb = b.createdAt;
      if (ta == null || tb == null) return 0;
      return ta.compareTo(tb);
    });
    return comments;
  }

  // Null on a comment I just posted, until the insert hands its id back. A
  // bubble with no id can be neither edited nor deleted yet.
  final String? id;
  final String authorId;
  final String displayName;
  final String text;
  // Local time, null when the row carried none.
  final DateTime? createdAt;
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
  // Facts about play at community scale, rendered as stickers on the card
  // and on the spot page. A spot can hold both.
  final bool isFirstSpot; // first to spot this prompt
  final bool isTopSpot; // most people reacting on this prompt
  // Emoji reaction, count of DISTINCT people who dropped it on this spot.
  final Map<String, int> reactionCounts;
  // Which emoji I personally dropped here, a player can drop more than one.
  final Set<String> myReactions;
  // The crew's thread on this spot, oldest first.
  final List<MemberComment> comments;

  // Only one frame is possible, and the trophy outranks the speed record.
  // Both badges still show, see SpotTile.
  SpotDistinction get distinction => isTopSpot
      ? SpotDistinction.topSpot
      : (isFirstSpot ? SpotDistinction.firstSpot : SpotDistinction.none);
}

// The pager. Swipe left for the next spot, right for the previous one, in
// the order the calling page lists them: newest first, days descending, so
// the swipe follows the list you tapped. It pages across what the caller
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
  late final PageController _pages = PageController(
    initialPage: _pageOf(widget.initialIndex),
  );
  // A favourite, a reaction, a comment or a deletion, anywhere in the session.
  bool _changed = false;
  // Spot or selfy, for the WHOLE pager. It lived in the page child until
  // 9 Sep, which Flutter rebuilds on every swipe, so the view you picked was
  // lost the moment you moved to the next spot.
  bool _showSelfie = false;
  // True while a page has its comment thread open. The pager then refuses to
  // swipe: with the keyboard up, a swipe moved to the next spot while the
  // keyboard stayed, and the typing landed in the wrong thread.
  final ValueNotifier<bool> _locked = ValueNotifier(false);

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
    _locked.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop(_changed);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _locked,
      builder: (_, locked, _) => PageView.builder(
      controller: _pages,
      physics: locked ? const NeverScrollableScrollPhysics() : null,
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
            onLock: (v) {
              if (mounted) _locked.value = v;
            },
            onClose: _close,
          ),
        };
      },
    ),
    );
  }
}

// One spot, full screen, Mix 3: one photo large, the other as a tilted
// thumbnail bottom left, and a tap swaps them. The owner's sticker sits top
// left, the reactions pill top right, and every action in one column,
// bottom right. A favourite is a private bookmark. Your own spot can be
// deleted, row and files together.
class _MemberSpotView extends StatefulWidget {
  const _MemberSpotView({
    super.key,
    required this.member,
    required this.isMine,
    required this.isFavorite,
    required this.showSelfie,
    required this.onSwap,
    required this.onChanged,
    required this.onLock,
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
  // Tells the pager to stop or resume swiping, see _MemberSpotScreenState.
  final ValueChanged<bool> onLock;
  final VoidCallback onClose;

  @override
  State<_MemberSpotView> createState() => _MemberSpotViewState();
}

class _MemberSpotViewState extends State<_MemberSpotView> {
  // The rail is a thumb arc round the bottom right corner: every button the
  // same size, centres on one circle of radius _railR, a fixed arc length
  // apart, so a thumb resting in the corner reaches them all at the same
  // stretch. Nothing in it is laid out in a column, so a label opening
  // beside a button can never push another one.
  static const double _btn = 52;
  static const double _railR = 170;
  // The arc runs from near the right edge down to near the bottom, a
  // quarter circle round the corner whatever the count: the top button is
  // pinned at _railTop degrees above the horizontal, the lowest at
  // _railBottom, the rest spread evenly between. Five buttons are 59 points
  // of arc apart, four are 79.
  static const double _railTop = 86;
  static const double _railBottom = 6;
  // Room above the arc for delete, which opens over More.
  static const double _railW = _railR + _btn;
  static const double _railH = _railR + _btn + 60;

  // The mode is shared across the pager now, so it can arrive on a spot whose
  // owner skipped the selfie. That page falls back to the target photo on its
  // own, without touching the mode the rest of the pager carries. Before this
  // the mode reset on every swipe, so the `!` on selfieUrl below could not be
  // reached; shared, it could.
  bool get _showSelfie => widget.showSelfie && widget.member.selfieUrl != null;
  late bool _fav = widget.isFavorite;
  // Which emoji I have dropped here, and the crew total per emoji. A player
  // can drop more than one, so this is a set and a map, not a single bool.
  late final Set<String> _myReactions = {...widget.member.myReactions};
  late final Map<String, int> _reactionCounts = {
    ...widget.member.reactionCounts,
  };
  bool _busy = false;
  // The thread, closed by default so it never covers the photo on arrival.
  bool _showComments = false;
  // The share sheet is being prepared, the photo is on its way down.
  bool _sharing = false;
  // The rail's More button, open: the actions wear their names and delete
  // shows beside the dots. Closed by default, a photo first.
  bool _expanded = false;
  late final List<MemberComment> _comments = [...widget.member.comments];

  // The thread opens over the photo and the pager stops swiping while it is
  // open, a swipe would leave the keyboard up over the next spot.
  void _setThread(bool open) {
    if (!open) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _showComments = open);
    widget.onLock(open);
  }

  @override
  void dispose() {
    // Gone while the thread is open (a delete, a close): hand the swipe back.
    if (_showComments) {
      final onLock = widget.onLock;
      WidgetsBinding.instance.addPostFrameCallback((_) => onLock(false));
    }
    super.dispose();
  }

  void _swap() => widget.onSwap();

  AppLocalizations get _l10n => AppLocalizations.of(context)!;

  void _snack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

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
      _snack(_l10n.memberFavoriteFailed('$e'));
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
      _snack(_l10n.memberReactionFailed('$e'));
    }
  }

  // A new comment is a new row, a player can leave several. It shows at once
  // with no id, then takes the id and the time the insert hands back, which
  // is what lets it be edited or deleted afterwards. The wordlist and the
  // 120 cap are both already checked by CommentOverlay before this runs; the
  // two CHECK constraints in the migration are the backstop for anything
  // that reaches the table some other way.
  Future<void> _postComment(String text) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    // displayName is never read on my own bubble, CommentOverlay only shows
    // it on everyone else's.
    final pending = MemberComment(
      authorId: uid,
      displayName: '',
      text: text,
      createdAt: DateTime.now(),
    );
    setState(() => _comments.add(pending));
    widget.onChanged();
    try {
      final row = await supabase
          .from('comments')
          .insert({'spot_id': widget.member.id, 'author_id': uid, 'text': text})
          .select('id, author_id, text, created_at')
          .single();
      if (!mounted) return;
      setState(() {
        final at = _comments.indexOf(pending);
        if (at >= 0) {
          _comments[at] = MemberComment.fromRow(row, fallbackName: '');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _comments.remove(pending));
      _snack(_l10n.memberCommentPostFailed('$e'));
    }
  }

  // Rewriting one of my own comments, in place.
  Future<void> _editComment(MemberComment comment, String text) async {
    final id = comment.id;
    final at = _comments.indexOf(comment);
    if (id == null || at < 0) return;
    setState(() {
      _comments[at] = MemberComment(
        id: id,
        authorId: comment.authorId,
        displayName: comment.displayName,
        text: text,
        createdAt: comment.createdAt,
      );
    });
    widget.onChanged();
    try {
      await supabase.from('comments').update({'text': text}).eq('id', id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final now = _comments.indexWhere((c) => c.id == id);
        if (now >= 0) _comments[now] = comment;
      });
      _snack(_l10n.memberCommentPostFailed('$e'));
    }
  }

  // Author-only: no crew-wide moderation control, this is a small closed
  // friend circle, SPEC.md section 4.
  Future<void> _deleteComment(MemberComment comment) async {
    final id = comment.id;
    final at = _comments.indexOf(comment);
    if (id == null || at < 0) return;
    setState(() => _comments.removeAt(at));
    widget.onChanged();
    try {
      await supabase.from('comments').delete().eq('id', id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _comments.insert(at.clamp(0, _comments.length), comment));
      _snack(_l10n.memberCommentDeleteFailed('$e'));
    }
  }

  Future<void> _confirmDelete() async {
    final l10n = _l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.memberDeleteTitle),
        content: Text(l10n.memberDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (ok == true) await _delete();
  }

  // Opens the iOS share sheet with the photo on screen, spot or selfie, as a
  // file: the sheet takes a path, and the photo only lives behind a signed
  // URL. Own spots only, see _actionRail.
  Future<void> _share() async {
    if (_sharing) return;
    final m = widget.member;
    final url = _showSelfie ? m.selfieUrl! : m.spotUrl;
    final size = MediaQuery.sizeOf(context);
    setState(() => _sharing = true);
    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final bytes = await consolidateHttpClientResponseBytes(response);
      client.close();
      final file = File(
        '${Directory.systemTemp.path}/spot-${m.id}-${_showSelfie ? 'selfie' : 'spot'}.jpg',
      );
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          // Required on iPad, ignored on iPhone.
          sharePositionOrigin: Rect.fromLTWH(size.width / 2, size.height / 2, 1, 1),
        ),
      );
    } catch (e) {
      if (mounted) _snack(_l10n.memberShareFailed('$e'));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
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
      _snack(_l10n.memberDeleteFailed('$e'));
      return;
    }
    if (!mounted) return;
    // Out of the pager rather than on to the next spot: the page under you
    // no longer exists. The caller reloads, the row and its files are gone.
    widget.onChanged();
    widget.onClose();
  }

  // "Sammy's spot" or "Sammy's selfy", the accent markers of the old title
  // dropped: the sticker carries one colour.
  String get _title {
    final name = widget.member.displayName;
    final marked = _showSelfie
        ? _l10n.memberSelfieTitle(name)
        : _l10n.memberSpotTitle(name);
    return marked.replaceAll('*', '');
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.member;
    // The large photo and the thumbnail, swappable.
    final bigUrl = _showSelfie ? m.selfieUrl! : m.spotUrl;
    final otherUrl = _showSelfie ? m.spotUrl : m.selfieUrl;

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
          const _PhotoShade(),
          if (_showComments)
            _thread(m, otherUrl)
          else
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SpotSizes.screenPadH,
                  vertical: SpotSizes.screenPadV,
                ),
                child: _spotLayer(m, otherUrl),
              ),
            ),
        ],
      ),
    );
  }

  // The resting spot page. Top: the owner's sticker on the left, the
  // reactions the spot took on the right. Bottom left: the last comments,
  // then the other photo as a thumbnail. Bottom right: the rail, close,
  // comments, reactions, so the thumb reaches all of it.
  Widget _spotLayer(MemberSpot m, String? otherUrl) {
    final hasReactions = _reactionCounts.values.any((c) => c > 0);
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 8,
          child: Row(
            crossAxisAlignment: .start,
            children: [
              Flexible(child: _titleSticker()),
              if (hasReactions) ...[
                const SizedBox(width: 12),
                Flexible(child: _reactionBar()),
              ],
            ],
          ),
        ),
        // A spot can hold both distinctions, and then wears both stickers.
        Positioned(
          left: 6,
          top: 76,
          child: Column(
            crossAxisAlignment: .start,
            children: [
              if (m.isTopSpot)
                SpotSticker(
                  label: SpotDistinctions.labelFor(
                    SpotDistinction.topSpot,
                  )!.replaceFirst(' ', '\n'),
                  color: SpotColors.pink,
                  angle: 0.227, // 13 degrees
                  circle: true,
                  size: 80,
                  fontSize: 14,
                ),
              if (m.isTopSpot && m.isFirstSpot) const SizedBox(height: 8),
              if (m.isFirstSpot)
                SpotSticker(
                  label: SpotDistinctions.labelFor(SpotDistinction.firstSpot)!,
                ),
            ],
          ),
        ),
        // The location and the other photo, bottom left. No comment bubbles
        // here since 10 Oct: the thread opens from the rail, whole.
        Positioned(left: 0, bottom: 0, child: _bottomLeft(m, otherUrl)),
        // The rail, on a thumb arc round the bottom right corner.
        Positioned(
          right: 0,
          bottom: 0,
          width: _railW,
          height: _railH,
          child: _actionRail(m),
        ),
      ],
    );
  }

  // Bottom left, top to bottom: the location, then the other photo of the
  // pair.
  Widget _bottomLeft(MemberSpot m, String? otherUrl) {
    final l10n = _l10n;
    return Column(
      crossAxisAlignment: .start,
      mainAxisSize: .min,
      children: [
        if (m.location != null) ...[
          _locationChip(m.location!),
          const SizedBox(height: 12),
        ],
        if (otherUrl != null)
          _Thumb(
            url: otherUrl,
            size: 112,
            onTap: _swap,
            label: _showSelfie ? l10n.memberSeeSpot : l10n.memberSeeSelfie,
          ),
      ],
    );
  }

  // The owner's name on a sticker: lime with black text on the spot, violet
  // with white text on the selfie.
  Widget _titleSticker() {
    final onSelfie = _showSelfie;
    return Transform.rotate(
      angle: -0.035, // -2 degrees
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: onSelfie ? SpotColors.electricViolet : SpotColors.bratLime,
          borderRadius: BorderRadius.circular(14),
          border: const Border.fromBorderSide(
            BorderSide(
              color: SpotColors.stickerBlack,
              width: SpotSizes.stickerBorder,
            ),
          ),
        ),
        child: Text(
          _title.toUpperCase(),
          style: GoogleFonts.anton(
            fontSize: 20,
            height: 1.1,
            color: onSelfie ? SpotColors.pureWhite : SpotColors.stickerBlack,
          ),
        ),
      ),
    );
  }

  Widget _locationChip(String location) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: SpotColors.stickerBlack,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: .min,
        children: [
          const Icon(
            Icons.place_outlined,
            size: 14,
            color: SpotColors.violetSoft,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              location,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: SpotColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // The crew total per emoji, on one black pill. A count turns lime when I
  // am one of the people in it.
  Widget _reactionBar() {
    final text = Theme.of(context).textTheme;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: SpotColors.stickerBlack,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: SpotColors.pureWhite,
            width: SpotSizes.stickerBorder,
          ),
        ),
        child: Row(
          mainAxisSize: .min,
          children: [
            for (final emoji in kReactionEmoji)
              if ((_reactionCounts[emoji] ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Row(
                    mainAxisSize: .min,
                    children: [
                      Text(emoji, style: const TextStyle(fontSize: 15)),
                      const SizedBox(width: 4),
                      Text(
                        '${_reactionCounts[emoji]}',
                        style: text.labelLarge?.copyWith(
                          fontSize: 12,
                          color: _myReactions.contains(emoji)
                              ? SpotColors.bratLime
                              : SpotColors.pureWhite,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  // The phrase a screen reader gives each emoji, not a literal "React with
  // X", see the ARB descriptions.
  String _reactionLabel(AppLocalizations l10n, String emoji) => switch (emoji) {
    '🔥' => l10n.memberActionReactFire,
    '😍' => l10n.memberActionReactHeart,
    '😂' => l10n.memberActionReactLaugh,
    '💅🏼' => l10n.memberActionReactNails,
    '🫰🏼' => l10n.memberActionReactFingerHeart,
    _ => emoji,
  };

  // Where button `i` of the arc sits, from the arc's pivot (the corner
  // button's centre, bottom right of the box).
  static double _railAngle(int i, int n) =>
      (_railBottom + (_railTop - _railBottom) * i / (n - 1)) * math.pi / 180;

  Offset _railCentre(int i, int n, {double extra = 0}) {
    final a = _railAngle(i, n);
    return Offset(
      _railW - _btn / 2 - _railR * math.cos(a),
      _railH - _btn / 2 - _railR * math.sin(a) - extra,
    );
  }

  // Every action on one arc, bottom to top: close, the thread, react, share
  // (my own spot), More. Closed it is bare icons; More turns its dots and
  // every action wears its name, on a pill to its left that floats over the
  // photo. Delete, on my own spot only, opens above the dots and carries no
  // name: it is one mis-tap from a photo and a row that do not come back, so
  // it is not an invitation.
  Widget _actionRail(MemberSpot m) {
    final l10n = _l10n;
    final items = <_RailEntry>[
      _RailEntry(
        label: l10n.memberActionBack,
        child: _RailButton(
          size: _btn,
          icon: Icons.close,
          label: l10n.memberActionBack,
          onTap: _busy ? null : widget.onClose,
        ),
      ),
      // Opens the thread over the photo, on my own spot or anyone else's:
      // unlike reactions, commenting on your own spot is allowed. The count on
      // its corner is the sign that there is something to read.
      _RailEntry(
        label: l10n.memberActionComments,
        child: _RailButton(
          size: _btn,
          icon: Icons.chat_bubble_outline,
          label: l10n.memberActionComments,
          badge: _comments.isEmpty ? null : '${_comments.length}',
          onTap: () => _setThread(true),
        ),
      ),
      if (kFavoritesEnabled)
        _RailEntry(
          label: l10n.feedFavorites,
          child: _RailButton(
            size: _btn,
            icon: _fav ? Icons.bookmark : Icons.bookmark_border,
            label: l10n.feedFavorites,
            iconColor: _fav ? SpotColors.bratLime : SpotColors.pureWhite,
            onTap: _toggleFavorite,
          ),
        ),
      // One trigger that opens a half circle of reactions, see _ReactionArc
      // below. Never on your own spot. Its half circle needs to know which way
      // the arc faces, so it is built once the slot is known.
      _RailEntry(
        label: l10n.memberActionReact,
        builder: (slot, n) => _ReactionArc(
          size: _btn,
          // Away from the corner the arc turns round, in maths convention.
          facing: math.pi - _railAngle(slot, n),
          emojis: kReactionEmoji,
          activeReactions: _myReactions,
          counts: _reactionCounts,
          enabled: !widget.isMine,
          triggerLabel: l10n.memberActionReact,
          labelFor: (emoji) => _reactionLabel(l10n, emoji),
          onReact: _toggleReaction,
        ),
      ),
      // The iOS share sheet, on my own spot only: a spot photo is the crew's,
      // so a player can send their own out and not somebody else's.
      if (widget.isMine)
        _RailEntry(
          label: l10n.memberActionShare,
          child: _RailButton(
            size: _btn,
            icon: Icons.ios_share,
            label: l10n.memberActionShare,
            onTap: _sharing ? null : _share,
          ),
        ),
      _RailEntry(
        label: l10n.memberActionMore,
        child: _RailButton(
          size: _btn,
          icon: Icons.more_vert,
          label: l10n.memberActionMore,
          turns: _expanded ? -0.25 : 0,
          onTap: () => setState(() => _expanded = !_expanded),
        ),
      ),
    ];
    final text = Theme.of(context).textTheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < items.length; i++)
          Positioned(
            left: _railCentre(i, items.length).dx - _btn / 2,
            top: _railCentre(i, items.length).dy - _btn / 2,
            width: _btn,
            height: _btn,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: items[i].builder?.call(i, items.length) ?? items[i].child!,
                ),
                // The name, floating over the photo to the left of its
                // button, ignored by touches.
                Positioned(
                  right: _btn + 8,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      opacity: _expanded ? 1 : 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: SpotColors.stickerBlack,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: SpotColors.pureWhite,
                              width: SpotSizes.stickerBorder,
                            ),
                          ),
                          child: Text(
                            items[i].label,
                            maxLines: 1,
                            style: text.bodyMedium?.copyWith(
                              color: SpotColors.pureWhite,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_expanded && widget.isMine)
          Positioned(
            left: _railCentre(items.length - 1, items.length, extra: 60).dx -
                _btn / 2,
            top: _railCentre(items.length - 1, items.length, extra: 60).dy -
                _btn / 2,
            width: _btn,
            height: _btn,
            child: _RailButton(
              size: _btn,
              icon: Icons.delete_outline,
              label: l10n.memberActionDelete,
              onTap: _busy ? null : _confirmDelete,
            ),
          ),
      ],
    );
  }

  // The thread, over the photo as its wallpaper: a dark band on top with the
  // way back, the other photo as a small thumbnail, the bubbles, then the
  // typing bar on a dark band of its own.
  Widget _thread(MemberSpot m, String? otherUrl) {
    final text = Theme.of(context).textTheme;
    final l10n = _l10n;
    final top = MediaQuery.of(context).padding.top;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Container(
          color: SpotColors.background,
          padding: EdgeInsets.fromLTRB(
            SpotSizes.screenPadH,
            top + SpotSizes.screenPadV,
            SpotSizes.screenPadH,
            18,
          ),
          child: Row(
            children: [
              _RoundPhotoButton(
                icon: Icons.chevron_left,
                label: l10n.memberBackToSpot,
                clear: true,
                onTap: () => _setThread(false),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  mainAxisSize: .min,
                  children: [
                    Text(
                      _title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.anton(
                        fontSize: 17,
                        height: 1.1,
                        color: SpotColors.pureWhite,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.memberCommentCount(_comments.length).toUpperCase(),
                      style: text.labelSmall,
                    ),
                  ],
                ),
              ),
              if (m.isTopSpot)
                SpotSticker(
                  label: SpotDistinctions.labelFor(
                    SpotDistinction.topSpot,
                  )!.replaceFirst(' ', '\n'),
                  color: SpotColors.pink,
                  angle: 0.21,
                  circle: true,
                  size: 44,
                  fontSize: 9,
                ),
            ],
          ),
        ),
        Expanded(
          child: CommentOverlay(
            comments: _comments,
            myId: supabase.auth.currentUser?.id,
            ownerId: m.playerId,
            busy: _busy,
            // The other photo rides above the bubbles, still tap to swap.
            leading: otherUrl == null
                ? null
                : _Thumb(
                    url: otherUrl,
                    size: 84,
                    onTap: _swap,
                    label: _showSelfie
                        ? l10n.memberSeeSpot
                        : l10n.memberSeeSelfie,
                    badge: false,
                  ),
            onClose: () => _setThread(false),
            onPost: _postComment,
            onEdit: _editComment,
            onDelete: _deleteComment,
          ),
        ),
      ],
    );
  }
}

// Two black gradients, top and bottom, so the stickers and the rail read on
// any photo without a panel over it.
class _PhotoShade extends StatelessWidget {
  const _PhotoShade();

  @override
  Widget build(BuildContext context) {
    Widget band(double height, double alpha, bool fromTop) => Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: fromTop ? Alignment.topCenter : Alignment.bottomCenter,
          end: fromTop ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            SpotColors.blackBrat.withValues(alpha: alpha),
            SpotColors.blackBrat.withValues(alpha: 0),
          ],
        ),
      ),
    );
    return IgnorePointer(
      child: Column(
        children: [
          band(140, 0.45, true),
          const Spacer(),
          band(300, 0.7, false),
        ],
      ),
    );
  }
}

// The other photo of the pair, as a tilted sticker. Its "border" is the
// container background showing through the padding, so the image clip can
// never eat it. The lime badge in its corner says it swaps.
// The violet edge round the other photo of the pair.
const double _thumbEdge = 4;

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.url,
    required this.size,
    required this.onTap,
    required this.label,
    this.badge = true,
  });

  final String url;
  final double size;
  final VoidCallback onTap;
  final String label;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.18;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Transform.rotate(
          angle: -0.14, // -8 degrees
          child: Container(
            width: size,
            height: size,
            // The edge is violet, 4 wide: the black sticker edge vanished on
            // a dark photo, and violet reads on both light and dark.
            padding: const EdgeInsets.all(_thumbEdge),
            decoration: BoxDecoration(
              color: SpotColors.electricViolet,
              borderRadius: BorderRadius.circular(radius),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(radius - _thumbEdge),
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: SpotColors.surfaceDark),
                  ),
                ),
                if (badge)
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: SpotColors.bratLime,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: SpotColors.stickerBlack,
                          width: SpotSizes.stickerBorder,
                        ),
                      ),
                      child: const Icon(
                        Icons.sync,
                        size: 12,
                        color: SpotColors.stickerBlack,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// The round 44 button that sits on a photo, close and back: translucent
// black with a white hairline. `clear` drops the fill, for the thread's dark
// band where there is no photo behind it.
class _RoundPhotoButton extends StatelessWidget {
  const _RoundPhotoButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.clear = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool clear;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Material(
          color: clear
              ? Colors.transparent
              : SpotColors.stickerBlack.withValues(alpha: 0.55),
          shape: CircleBorder(
            side: BorderSide(
              color: SpotColors.pureWhite.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Icon(icon, size: 20, color: SpotColors.pureWhite),
          ),
        ),
      ),
    );
  }
}

// A rail button: a black disc with a thick white border, and a small lime
// count on its corner when it has one to show. Its name, when the rail is
// open, is drawn by _actionRail on a pill beside it, not here.
class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.size,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
    this.turns = 0,
    this.iconColor = SpotColors.pureWhite,
  });

  final double size;
  final IconData icon;
  // What a screen reader says, always.
  final String label;
  // Null disables the button, which fades rather than disappearing.
  final VoidCallback? onTap;
  final String? badge;
  // Turns the icon is rotated to, animated. More tips its dots from vertical
  // to horizontal as the names come out, the one bit of feedback saying the
  // rail opened rather than that something appeared next to it.
  final double turns;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: Material(
                color: SpotColors.stickerBlack,
                shape: const CircleBorder(
                  side: BorderSide(
                    color: SpotColors.pureWhite,
                    width: SpotSizes.stickerBorder,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Center(
                    child: AnimatedRotation(
                      turns: turns,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: Icon(icon, size: size * 0.42, color: iconColor),
                    ),
                  ),
                ),
              ),
            ),
            if (badge != null)
              Positioned(
                top: -8,
                right: -8,
                child: IgnorePointer(child: _CountBadge(badge!, lime: true)),
              ),
          ],
        ),
      ),
    );
  }
}

// One slot of the rail: its name, and either a ready button or a builder that
// learns which slot of the arc it landed on.
class _RailEntry {
  const _RailEntry({required this.label, this.child, this.builder});

  final String label;
  final Widget? child;
  final Widget Function(int slot, int count)? builder;
}

// The small count that rides a button's corner: lime with a black edge on
// the rail, black with a white edge on a reaction.
class _CountBadge extends StatelessWidget {
  const _CountBadge(this.label, {required this.lime});

  final String label;
  final bool lime;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: lime ? SpotColors.bratLime : SpotColors.stickerBlack,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: lime ? SpotColors.stickerBlack : SpotColors.pureWhite,
          width: 2,
        ),
      ),
      child: Text(
        label,
        style: text.labelLarge?.copyWith(
          fontSize: 11,
          height: 1,
          color: lime ? SpotColors.stickerBlack : SpotColors.pureWhite,
        ),
      ),
    );
  }
}

// One trigger that bursts open into an arc of reaction choices, the
// Facebook/Messenger reaction-picker pattern. Stays local to this screen:
// nowhere else in the app puts an interactive rail over a full-screen photo,
// the crew page only ever shows reaction COUNTS under a card (read-only, no
// tap).
//
// Mix 3: the trigger is a lime disc, the choices are white discs carrying
// the crew's count on their corner, lime edged when the choice is mine, and
// the photo dims behind the open arc.
class _ReactionArc extends StatefulWidget {
  const _ReactionArc({
    required this.size,
    required this.facing,
    required this.emojis,
    required this.activeReactions,
    required this.counts,
    required this.enabled,
    required this.triggerLabel,
    required this.labelFor,
    required this.onReact,
  });

  // The trigger's diameter, the same as every other button of the rail.
  final double size;
  // The direction the half circle opens towards, in radians, maths
  // convention (0 due right, anticlockwise): away from the rail's corner.
  final double facing;
  final List<String> emojis;
  // Which of `emojis` I have already dropped here.
  final Set<String> activeReactions;
  // The crew total per emoji, for the small count on each choice.
  final Map<String, int> counts;
  // False on my own spot. The trigger still renders, faded rather than
  // hidden: an action you cannot take has to stay legible as an action that
  // exists.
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
  // duration and the same curve, forward or in reverse. Nothing here is
  // removed from the tree on a boolean: every icon's position, scale and
  // opacity are read straight off this controller's value, whichever way it
  // is currently running.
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

  static const double _item = 58;
  // The choices sit on a full half circle round the trigger, the half that
  // faces away from the rail's corner, evenly spread end to end. At 110 the
  // neighbours of five are 84 apart, 26 clear of each other. The rail's other
  // buttons lie under the dim while it is open, so the half circle is free to
  // cross them.
  static const double _radius = 110;
  // Fraction of the open duration each later icon waits before its own
  // entrance starts, the "slight stagger".
  static const double _staggerStep = 0.1;
  // The Overlay box the arc is positioned inside. The trigger's centre sits
  // at (_cx, _cy) in it, and every pixel the arc draws has to be INSIDE the
  // box, or it paints but never takes a tap, see the LayerLink comment above.
  static const double _boxW = 2 * (_radius + _item / 2) + 8;
  static const double _boxH = _boxW;
  static const double _cx = _boxW / 2;
  static const double _cy = _boxH / 2;

  // Angle of choice `index`, standard maths convention (0 is due right,
  // anticlockwise): the half circle from facing - 90 to facing + 90.
  double _angle(int index) {
    final n = widget.emojis.length;
    return widget.facing - math.pi / 2 + math.pi * index / (n - 1);
  }

  @override
  void didUpdateWidget(_ReactionArc oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The entry lives outside this State's subtree, so a new count or a new
    // "mine" from the parent never reaches it on its own. After the frame:
    // marking it dirty while this one is still building is refused.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_entry?.mounted ?? false)) _entry!.markNeedsBuild();
    });
  }

  @override
  void dispose() {
    if (_entry?.mounted ?? false) _entry!.remove();
    _open.dispose();
    _landing?.dispose();
    super.dispose();
  }

  void _toggleOpen() {
    _entry ??= OverlayEntry(builder: (_) => _overlay());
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
  // the physical confirmation session 10 asks for. The tray STAYS OPEN: a
  // player can drop several reactions on one spot, and closing after each
  // one made them reopen it every time. The cross, or a tap on the dim,
  // closes it.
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
  }

  // One or two small copies drifting outward and fading, the physical
  // confirmation a drop landed. Two rather than one so it reads as a burst
  // and not a single glitch; more would crowd the button.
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

  // One choice: a white disc, the emoji, the crew's count on its corner. A
  // small fixed tilt per slot, so the burst reads as thrown rather than
  // ruled. Lime ringed when I already dropped it.
  Widget _disc(int index, String emoji) {
    const tilts = [-0.105, 0.087, -0.07, 0.122, -0.087];
    final mine = widget.activeReactions.contains(emoji);
    final count = widget.counts[emoji] ?? 0;
    return Semantics(
      button: true,
      label: widget.labelFor(emoji),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _drop(index, emoji),
        child: Transform.rotate(
          angle: tilts[index % tilts.length],
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: _item,
                height: _item,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SpotColors.pureWhite,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: mine ? SpotColors.bratLime : SpotColors.stickerBlack,
                    width: SpotSizes.stickerBorder,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x73000000),
                      blurRadius: 16,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 32)),
              ),
              if (count > 0)
                Positioned(
                  top: -8,
                  right: -8,
                  child: _CountBadge('$count', lime: false),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // One slot of the arc. It flies out from the trigger on the open clock,
  // staggered, and a drop makes it swell and shed two small ghosts.
  Widget _arcItem(int index) {
    final emoji = widget.emojis[index];
    final angle = _angle(index);
    final staggerStart = (index * _staggerStep).clamp(0.0, 0.85);
    final entrance = CurvedAnimation(
      parent: _open,
      curve: Interval(staggerStart, 1, curve: Curves.easeOutBack),
    );
    final landing = (_landing != null && _landedIndex == index)
        ? _landing
        : null;

    return AnimatedBuilder(
      animation: Listenable.merge([entrance, ?landing]),
      builder: (context, child) {
        // Unclamped: easeOutBack briefly pushes this past 1, the burst's own
        // overshoot on the way out and, played backwards, on the way in.
        final raw = entrance.value;
        final bump = landing == null
            ? 1.0
            : 1 + 0.55 * math.sin(landing.value * math.pi);
        // -sin, not sin: the angle is in maths convention (y up), screen
        // coordinates grow downward.
        final dx = math.cos(angle) * _radius * raw;
        final dy = -math.sin(angle) * _radius * raw;
        const half = _item / 2;
        return Positioned(
          left: _cx - half + dx,
          top: _cy - half + dy,
          width: _item,
          height: _item,
          child: Opacity(
            opacity: raw.clamp(0.0, 1.0),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (landing != null) ..._ghosts(emoji, landing),
                Transform.scale(scale: raw * bump, child: child),
              ],
            ),
          ),
        );
      },
      child: _disc(index, emoji),
    );
  }

  // The lime disc, shared by the resting trigger and its copy over the dim.
  Widget _triggerDisc({required bool open}) {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: SpotColors.bratLime,
        shape: BoxShape.circle,
        border: Border.all(
          color: SpotColors.stickerBlack,
          width: SpotSizes.stickerBorder,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Icon(
        open ? Icons.close : Icons.add_reaction_outlined,
        size: widget.size * (open ? 0.46 : 0.52),
        color: SpotColors.stickerBlack,
      ),
    );
  }

  // What the Overlay holds: the dim over the whole screen, a tap on it
  // closes, then the arc and a copy of the trigger turned into a cross.
  Widget _overlay() {
    // Material, or every emoji drawn here wears the yellow double underline
    // Flutter gives a Text with no text style above it: an Overlay entry
    // sits outside the Scaffold that provides one.
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_isOpen,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleOpen,
                child: FadeTransition(
                  opacity: _open,
                  child: const ColoredBox(color: Color(0x8C0A080E)),
                ),
              ),
            ),
          ),
          Positioned(left: 0, top: 0, child: _follower()),
        ],
      ),
    );
  }

  // The arc itself, positioned in the app's Overlay rather than under the
  // trigger: see the LayerLink comment above for why it has to live here to
  // be tappable at all. CompositedTransformFollower keeps it locked to the
  // trigger's on-screen position through swipes and rotation without this
  // widget ever measuring anything by hand.
  Widget _follower() {
    final count = widget.emojis.length;
    // The follower is the OUTERMOST widget, and IgnorePointer sits inside it.
    // The other way round, IgnorePointer tests a tap against its own box,
    // which is laid out at the top left of the screen, so every tap further
    // down was refused and fell through to the dim: the arc was drawn and
    // dead to touch. A follower tests children through its transform instead.
    return CompositedTransformFollower(
      link: _link,
      targetAnchor: Alignment.center,
      // topLeft, so the maths never depends on the follower's own size,
      // which the Overlay does not let it choose. The real shift lives in
      // `offset`, computed by hand.
      followerAnchor: Alignment.topLeft,
      offset: const Offset(-_cx, -_cy),
      child: IgnorePointer(
        ignoring: !_isOpen,
        child: SizedBox(
          width: _boxW,
          height: _boxH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < count; i++) _arcItem(i),
              // The trigger again, above the dim, as the cross that closes.
              Positioned(
                left: _cx - widget.size / 2,
                top: _cy - widget.size / 2,
                child: FadeTransition(
                  opacity: _open,
                  child: GestureDetector(
                    onTap: _toggleOpen,
                    child: _triggerDisc(open: true),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.triggerLabel,
      child: Opacity(
        opacity: widget.enabled ? 1 : 0.4,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? _toggleOpen : null,
          child: CompositedTransformTarget(
            link: _link,
            child: _triggerDisc(open: false),
          ),
        ),
      ),
    );
  }
}

// The card that opens a day inside the pager: the crew page's section heading
// given a full screen. The day in pink, then that day's dare on the mission
// card, the way Today shows it, because it is the same dare.
//
// One in front of every group, the first included. Going forward it announces
// the day you are entering, the pager running newest first; going back it
// reads as the title card of the day you are leaving. It carries a close of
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

    return Scaffold(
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
                child: _RoundPhotoButton(
                  icon: Icons.close,
                  label: l10n.memberActionBack,
                  clear: true,
                  onTap: onClose,
                ),
              ),
              const Spacer(),
              Text(
                dayLabel(date, l10n.feedToday).toUpperCase(),
                style: text.labelLarge?.copyWith(
                  fontSize: 12,
                  letterSpacing: 1.68,
                  color: SpotColors.pink,
                ),
              ),
              const SizedBox(height: 10),
              MissionCard(text: title, fontSize: 36),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}
