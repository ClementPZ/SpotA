import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show consolidateHttpClientResponseBytes, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../crew.dart';
import '../invite.dart';
import '../l10n/app_localizations.dart';
import '../main.dart';
import '../member_spot.dart';
import '../prompt_text.dart';
import '../share_card.dart';
import '../theme.dart';
import '../widgets/comment_overlay.dart';
import '../widgets/reaction_arc.dart';
import '../widgets/slay_pile.dart';
import '../widgets/spot_image.dart';
import 'today.dart';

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
    this.onViewed,
    this.openComments = false,
  });

  final List<MemberSpot> spots;
  final int initialIndex;
  // The player, to tell my own spots from everyone else's.
  final String? uid;
  // The spot ids I have favourited, read once per page.
  final Set<String> favorites;
  // Called with the id of each spot the pager lands on, so the crew page can
  // anchor on the last one seen when the player comes back.
  final ValueChanged<String>? onViewed;
  // The spot the pager opens on shows its comments at once. A tap on a
  // comment notification lands here, lib/notification_routes.dart.
  final bool openComments;

  @override
  State<MemberSpotScreen> createState() => _MemberSpotScreenState();
}

// What the pager holds. A day card opens every group of spots sharing a
// promptDate, so scrolling into a day announces its dare before showing
// anybody's answer to it.
// Bumped when a spot page closes after a reaction, a comment, a reaction on a
// comment or a deletion. The crew page listens and reloads.
final ValueNotifier<int> spotsChanged = ValueNotifier(0);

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
    // However the page went, the close button, the iOS back swipe or a
    // notification replacing the stack: a change made here tells the crew
    // page to read again. The pop result alone missed the swipe, and the
    // crew page reopened spots from its old copy (build 24 feedback).
    if (_changed) spotsChanged.value++;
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
      onPageChanged: (i) {
        final page = _built[i];
        if (page is _SpotPage) widget.onViewed?.call(page.spot.id);
      },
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
            showComments: widget.openComments &&
                p.spot.id == widget.spots[widget.initialIndex].id,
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
    this.showComments = false,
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
  // Arrive with the comments shown, see MemberSpotScreen.openComments.
  final bool showComments;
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

// Kept alive across the pager, build 26: a PageView drops the pages it leaves,
// and a spot swiped back to was rebuilt from the copy it opened with, so the
// reactions, comments and comment reactions made a moment before were gone
// from the screen while the base held them (build 24 feedback, 22 Oct 2026).
class _MemberSpotViewState extends State<_MemberSpotView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // The rail is one right-aligned column, bottom right. Comments and react
  // are 15% bigger than the other buttons, 60 against 52. Every row is padded
  // so its icon sits on the centre line of the widest, otherwise right edges
  // align and centres drift.
  static const double _railGap = 14;
  static const double _btn = 52;
  static const double _railMax = 60;
  // Room the comments leave on the right for the rail: its width, and a gap.
  static const double _railClear = _railMax + 16;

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
  // The emoji I made the hidden sweep on, each counts twice in the crew total:
  // the first tap on one takes the extra one off, a second takes the reaction
  // off. SLAY stamps pile up, one per player who swept slay, mine tracked
  // apart so it goes when I take it back.
  late final Set<String> _mySwept = {...widget.member.mySwept};
  late final int _othersSlay =
      widget.member.slayCount -
      (widget.member.mySwept.contains(kReactionEmoji.first) ? 1 : 0);
  int get _slayCount =>
      _othersSlay + (_mySwept.contains(kReactionEmoji.first) ? 1 : 0);
  bool _busy = false;
  // The comments, hidden by default so they never cover the photo on arrival,
  // unless a comment notification brought the player here. The comment button
  // on the rail shows and hides them, nothing else on the spot page moves.
  late bool _showComments = widget.showComments;
  // The reactions pill grown into the list of who reacted.
  bool _reactorsOpen = false;
  // The typing bar is open, the edit screen: the rail and the stickers step
  // aside and the pager stops swiping, so the keyboard cannot end up over the
  // next spot.
  bool _composing = false;
  // The share sheet is being prepared, the photo is on its way down.
  bool _sharing = false;
  // The rail's More button, open: the actions wear their names and delete
  // shows beside the dots. Closed by default, a photo first.
  bool _expanded = false;
  late final List<MemberComment> _comments = [...widget.member.comments];
  // Reactions on the comments, comment id to voter to emoji, one each. Read
  // with the spot, then kept live here: my picks at once, the team's off the
  // wire.
  late final Map<String, Map<String, String>> _commentReactions = {
    for (final c in widget.member.comments)
      if (c.id != null) c.id!: {...c.reactions},
  };

  void _toggleComments() => setState(() => _showComments = !_showComments);

  // The edit screen opens and closes with the typing bar.
  void _setComposing(bool open) {
    if (!open) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _composing = open);
    widget.onLock(open);
  }

  // Comments arrive as they are written: the thread of the spot on screen
  // listens to the comments table. Mine are left out, a post, a rewrite and a
  // delete already show at once on this phone, and a second copy of them from
  // the wire would pile up next to the first.
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _channel = supabase
        .channel('comments:${widget.member.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'comments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'spot_id',
            value: widget.member.id,
          ),
          callback: (payload) => _heardInsert(payload.newRecord),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'comments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'spot_id',
            value: widget.member.id,
          ),
          callback: (payload) => _heardUpdate(payload.newRecord),
        )
        // A delete carries only the id of the row and cannot be filtered by
        // spot, so every delete of the crew arrives and only the ids of this
        // thread match.
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'comments',
          callback: (payload) => _heardDelete(payload.oldRecord['id']),
        )
        // Reactions on comments carry no spot, so the whole crew's arrive and
        // only those on a comment of this thread are kept. A delete carries
        // the key, the comment and the voter.
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'comment_reactions',
          callback: (payload) => _heardCommentReaction(payload.newRecord),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'comment_reactions',
          callback: (payload) => _heardCommentReaction(payload.newRecord),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'comment_reactions',
          callback: (payload) => _heardCommentReaction(
            payload.oldRecord,
            removed: true,
          ),
        )
        .subscribe();
  }

  Future<void> _heardInsert(Map<String, dynamic> row) async {
    final id = row['id'] as String?;
    final author = row['author_id'] as String?;
    if (id == null || author == null) return;
    if (author == supabase.auth.currentUser?.id) return;
    if (_comments.any((c) => c.id == id)) return;
    // The wire carries no name: ask for it once.
    String? name;
    try {
      final player = await supabase
          .from('players')
          .select('display_name')
          .eq('id', author)
          .maybeSingle();
      name = player?['display_name'] as String?;
    } catch (e) {
      debugPrint('[comments] name lookup failed: $e');
    }
    if (!mounted || _comments.any((c) => c.id == id)) return;
    final comment = MemberComment.fromRow({
      ...row,
      'players': {'display_name': name},
    }, fallbackName: _l10n.commonAMate);
    setState(() {
      _comments.add(comment);
      _comments.sort((a, b) {
        final ta = a.createdAt, tb = b.createdAt;
        return ta == null || tb == null ? 0 : ta.compareTo(tb);
      });
    });
    widget.onChanged();
  }

  void _heardUpdate(Map<String, dynamic> row) {
    final id = row['id'] as String?;
    if (id == null || row['author_id'] == supabase.auth.currentUser?.id) return;
    final at = _comments.indexWhere((c) => c.id == id);
    if (at < 0) return;
    final old = _comments[at];
    setState(() {
      _comments[at] = MemberComment(
        id: id,
        authorId: old.authorId,
        displayName: old.displayName,
        text: row['text'] as String? ?? old.text,
        createdAt: old.createdAt,
      );
    });
  }

  void _heardCommentReaction(
    Map<String, dynamic> row, {
    bool removed = false,
  }) {
    final commentId = row['comment_id'] as String?;
    final voter = row['voter_id'] as String?;
    if (commentId == null || voter == null) return;
    if (voter == supabase.auth.currentUser?.id) return;
    if (!_comments.any((c) => c.id == commentId)) return;
    final emoji = row['emoji'] as String?;
    setState(() {
      final map = _commentReactions.putIfAbsent(commentId, () => {});
      if (removed || emoji == null) {
        map.remove(voter);
      } else {
        map[voter] = emoji;
      }
    });
    widget.onChanged();
  }

  void _heardDelete(Object? id) {
    if (id is! String) return;
    final at = _comments.indexWhere((c) => c.id == id);
    // My own delete already took it out.
    if (at < 0) return;
    setState(() => _comments.removeAt(at));
    widget.onChanged();
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) supabase.removeChannel(channel);
    // Gone while typing (a delete, a close): hand the swipe back.
    if (_composing) {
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
    // After the hidden sweep a reaction counts twice, and the first tap only
    // takes the extra one back.
    if (_mySwept.contains(emoji)) {
      setState(() {
        _mySwept.remove(emoji);
        _reactionCounts[emoji] = (_reactionCounts[emoji] ?? 0) - 1;
      });
      widget.onChanged();
      try {
        await supabase
            .from('reactions')
            .update({'swept': false})
            .eq('spot_id', widget.member.id)
            .eq('voter_id', uid)
            .eq('emoji', emoji);
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _mySwept.add(emoji);
          _reactionCounts[emoji] = (_reactionCounts[emoji] ?? 0) + 1;
        });
        _snack(_l10n.memberReactionFailed('$e'));
      }
      return;
    }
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

  // The hidden move: a thumb swept over the choices from the bottom up to
  // slay, love eyes or fire drops that reaction flagged, and it counts twice.
  // Slay also stamps the spot SLAY for the crew. Sweeping over a reaction I
  // already dropped only adds the extra one, over one already swept does
  // nothing.
  Future<void> _sweepReact(String emoji) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null || _mySwept.contains(emoji)) return;
    final added = !_myReactions.contains(emoji);
    final bump = added ? 2 : 1;
    setState(() {
      _mySwept.add(emoji);
      _myReactions.add(emoji);
      _reactionCounts[emoji] = (_reactionCounts[emoji] ?? 0) + bump;
    });
    widget.onChanged();
    try {
      await supabase.from('reactions').upsert({
        'spot_id': widget.member.id,
        'voter_id': uid,
        'emoji': emoji,
        'swept': true,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mySwept.remove(emoji);
        if (added) _myReactions.remove(emoji);
        _reactionCounts[emoji] = (_reactionCounts[emoji] ?? 0) - bump;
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

  // My reaction on a comment: an emoji sets it, replacing the one before,
  // null takes it off. Shown at once, put back if the write fails.
  Future<void> _reactToComment(MemberComment comment, String? emoji) async {
    final id = comment.id;
    final uid = supabase.auth.currentUser?.id;
    if (id == null || uid == null) return;
    final map = _commentReactions.putIfAbsent(id, () => {});
    final before = map[uid];
    if (before == emoji) return;
    setState(() {
      if (emoji == null) {
        map.remove(uid);
      } else {
        map[uid] = emoji;
      }
    });
    // The crew page reloads on the way back, like after a comment. Without it
    // the spot reopened from its old copy, reaction gone (build 24 feedback).
    widget.onChanged();
    HapticFeedback.lightImpact();
    try {
      if (emoji == null) {
        await supabase
            .from('comment_reactions')
            .delete()
            .eq('comment_id', id)
            .eq('voter_id', uid);
      } else {
        await supabase.from('comment_reactions').upsert(
          {'comment_id': id, 'voter_id': uid, 'emoji': emoji},
          onConflict: 'comment_id,voter_id',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (before == null) {
          map.remove(uid);
        } else {
          map[uid] = before;
        }
      });
      _snack(_l10n.memberCommentReactFailed('$e'));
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

  // A comment reported, from a long press on somebody else's bubble. The row
  // keeps the words as they are now, the author can rewrite or delete them
  // afterwards (20261116130000_report_comment.sql).
  Future<void> _reportComment(MemberComment comment) async {
    final me = supabase.auth.currentUser?.id;
    final id = comment.id;
    if (me == null || id == null) return;
    try {
      await supabase.from('reports').insert({
        'reporter_id': me,
        'reported_id': comment.authorId,
        'spot_id': widget.member.id,
        'comment_id': id,
        'comment_text': comment.text,
      });
      if (mounted) _snack(_l10n.memberReported);
    } catch (e) {
      if (mounted) _snack(_l10n.memberActionFailed('$e'));
    }
  }

  // Report, block, remove: what the App Store asks of an app that shows what
  // people post. A report is a row somebody reads in the dashboard. A block and
  // a removal both take the player out of the crew and close the page, the
  // spot under it is no longer the viewer's to see.
  Future<void> _openSafety() async {
    final l10n = _l10n;
    final m = widget.member;
    final name = m.displayName;
    final text = Theme.of(context).textTheme;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: SpotColors.surfaceDark,
        title: Text(l10n.memberReportTitle, style: text.bodySmall),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('report'),
            child: Text(l10n.memberReportSpot, style: text.bodyMedium),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('remove'),
            child: Text(l10n.memberRemoveFriend(name), style: text.bodyMedium),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('block'),
            child: Text(
              l10n.memberBlockPlayer(name),
              style: text.bodyMedium?.copyWith(color: SpotColors.pink),
            ),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final me = supabase.auth.currentUser?.id;
    if (me == null) return;
    try {
      switch (choice) {
        case 'report':
          await supabase.from('reports').insert({
            'reporter_id': me,
            'reported_id': m.playerId,
            'spot_id': m.id,
          });
          if (mounted) _snack(l10n.memberReported);
        case 'remove':
          await removeFriend(m.playerId);
          if (!mounted) return;
          _snack(l10n.memberRemovedDone(name));
          widget.onChanged();
          widget.onClose();
        case 'block':
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(l10n.memberBlockTitle(name)),
              content: Text(l10n.memberBlockBody),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(l10n.commonCancel),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(l10n.memberBlockCta),
                ),
              ],
            ),
          );
          if (ok != true || !mounted) return;
          await supabase.rpc('block_player', params: {'p_id': m.playerId});
          // Their photos kept on the phone go with them.
          await clearPhotoCache();
          if (!mounted) return;
          _snack(l10n.memberBlockedDone(name));
          widget.onChanged();
          widget.onClose();
      }
    } catch (e) {
      if (mounted) _snack(l10n.memberActionFailed('$e'));
    }
  }

  Future<void> _confirmDelete() async {
    final l10n = _l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.memberDeleteTitle),
        content: Text(
          _reopensToday ? l10n.memberDeleteTodayBody : l10n.memberDeleteBody,
        ),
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

  // Opens the iOS share sheet with the spot page as a story picture, see
  // renderSpotCard. Own spots only, see _actionRail. Both photos are fetched
  // here because they only live behind signed URLs, and the card is drawn
  // from their bytes.
  Future<void> _share() async {
    if (_sharing) return;
    final m = widget.member;
    final l10n = _l10n;
    final size = MediaQuery.sizeOf(context);
    setState(() => _sharing = true);
    try {
      final client = HttpClient();
      Future<Uint8List> fetch(String url) async {
        final request = await client.getUrl(Uri.parse(url));
        final response = await request.close();
        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}');
        }
        return consolidateHttpClientResponseBytes(response);
      }

      final bytes = await Future.wait([
        fetch(m.spotUrl),
        if (m.selfieUrl != null) fetch(m.selfieUrl!),
      ]);
      client.close();
      final file = await renderSpotCard(
        spotBytes: bytes[0],
        selfieBytes: bytes.length > 1 ? bytes[1] : null,
        name: m.displayName,
        dare: m.isFree ? '' : m.promptText,
        kicker: 'Spotted',
        foot: l10n.shareCardFoot,
        stamps: [
          if (m.isFree) (label: 'FREE SPOT', color: SpotColors.bratYellow),
          if (m.isFirstSpot)
            (
              label: SpotDistinctions.labelFor(SpotDistinction.firstSpot)!,
              color: SpotDistinctions.colorFor(SpotDistinction.firstSpot)!,
            ),
          if (m.isTopSpot)
            (
              label: SpotDistinctions.labelFor(SpotDistinction.topSpot)!,
              color: SpotDistinctions.colorFor(SpotDistinction.topSpot)!,
            ),
          if (_slayCount > 0)
            (
              label: _slayCount > 1 ? 'SLAY x$_slayCount' : 'SLAY',
              color: SpotColors.electricViolet,
            ),
        ],
      );
      // My own invite under my own spot, see shareLinkFor. A failed read
      // falls back to the bare page, the share itself must not fail on it.
      String? code;
      try {
        final me = await supabase
            .from('players')
            .select('invite_code')
            .eq('id', m.playerId)
            .single();
        code = me['invite_code'] as String?;
      } catch (e) {
        debugPrint('[member] invite code read failed: $e');
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: shareLinkFor(code, m.displayName),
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
      // The photos and the small copies written beside them (capture.dart).
      await supabase.storage.from('spots').remove([
        m.spotPath,
        thumbPathOf(m.spotPath),
        if (m.spotPath.endsWith('_spot.jpg'))
          '${m.spotPath.substring(0, m.spotPath.length - 9)}_teaser.jpg',
        if (m.selfiePath != null) m.selfiePath!,
        if (m.selfiePath != null) thumbPathOf(m.selfiePath!),
      ]);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(_l10n.memberDeleteFailed('$e'));
      return;
    }
    if (!mounted) return;
    // Deleting my answer to today's dare starts the day over, Clement's call
    // 19 Oct 2026: back to the dare, the crew locked again, a new post open.
    // The whole stack goes, the crew page under it was unlocked by a spot
    // that no longer exists. Today reloads, finds no spot and re-arms the
    // 11:55 notification if it is still ahead.
    if (_reopensToday) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const TodayScreen(autoOpenFeed: true),
        ),
        (_) => false,
      );
      return;
    }
    // Out of the pager rather than on to the next spot: the page under you
    // no longer exists. The caller reloads, the row and its files are gone.
    widget.onChanged();
    widget.onClose();
  }

  // My own answer to today's dare, as opposed to a free spot or an older day.
  bool get _reopensToday =>
      widget.isMine &&
      !widget.member.isFree &&
      widget.member.promptDate == todayKey();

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
    super.build(context);
    final m = widget.member;
    // The large photo and the thumbnail, swappable.
    final bigUrl = _showSelfie ? m.selfieUrl! : m.spotUrl;
    final otherUrl = _showSelfie ? m.spotUrl : m.selfieUrl;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          SpotImage(
            url: bigUrl,
            path: (_showSelfie ? m.selfiePath : m.spotPath) ?? bigUrl,
            gapless: true,
          ),
          const _PhotoShade(),
          // The spot page keeps every element and control while the comments
          // are shown; only the typing bar takes the screen.
          if (!_composing)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SpotSizes.screenPadH,
                  vertical: SpotSizes.screenPadV,
                ),
                child: _spotLayer(m, otherUrl),
              ),
            ),
          if (_showComments) _commentsLayer(m),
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
        // The stamps, top left, a third of the first one over the name sticker
        // and each next one a third over the one before.
        Positioned(left: 6, top: 0, child: _stickerPile(m)),
        // The location and the other photo, bottom left.
        Positioned(left: 0, bottom: 0, child: _bottomLeft(m, otherUrl)),
        // The dare this spot answers, between the thumbnail and the rail.
        if (!m.isFree)
          Positioned(
            left: otherUrl != null ? 130 : 0,
            right: 74,
            bottom: 14,
            child: _dareLine(m),
          ),
        // The rail, one column pinned bottom right.
        Positioned(right: 0, bottom: 0, child: _actionRail(m)),
      ],
    );
  }

  // FREE SPOT, 1ST SPOT, TOP SPOT and the SLAY stamps overlap at the top
  // left, each new one a third over the one above it and a little to the
  // right, so every one stays partly in view. Bottom to top: 1ST SPOT, TOP
  // SPOT, SLAY, the later in the list drawn over the earlier.
  Widget _stickerPile(MemberSpot m) {
    final layers = <(Widget, double)>[
      if (m.isFree)
        (
          SpotSticker(
            label: 'FREE SPOT',
            color: SpotColors.bratYellow,
            angle: -0.157, // 9 degrees, counter clockwise
          ),
          34,
        ),
      if (m.isFirstSpot)
        (
          SpotSticker(
            label: SpotDistinctions.labelFor(SpotDistinction.firstSpot)!,
            color: SpotDistinctions.colorFor(SpotDistinction.firstSpot)!,
          ),
          34,
        ),
      if (m.isTopSpot)
        (
          SpotSticker(
            label: SpotDistinctions.labelFor(
              SpotDistinction.topSpot,
            )!.replaceFirst(' ', '\n'),
            color: SpotDistinctions.colorFor(SpotDistinction.topSpot)!,
            angle: 0.227, // 13 degrees
            circle: true,
            size: 80,
            fontSize: 14,
          ),
          80,
        ),
      if (_slayCount > 0)
        (SlayPile(count: _slayCount), SlayPile.height(_slayCount)),
    ];
    if (layers.isEmpty) return const SizedBox.shrink();
    var left = 0.0;
    // The name sticker ends about 52 down the page. The first stamp only
    // grazes its foot, 12 points at most: a third of a tall stamp, the SLAY
    // pile alone, covered the name.
    double top = 52 - math.min(layers.first.$2 / 3, 12.0);
    var height = 0.0;
    final children = <Widget>[];
    for (final (w, h) in layers) {
      children.add(Positioned(left: left, top: top, child: w));
      height = math.max(height, top + h);
      // The next one sits to the right and lower, its top third over the
      // foot of this one.
      left += 26;
      top += h * 2 / 3;
    }
    return SizedBox(
      width: 190,
      height: height,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
  }

  // The dare, plain: the theme's body font in white, a soft shadow so it
  // reads on any photo.
  Widget _dareLine(MemberSpot m) {
    final text = Theme.of(context).textTheme;
    return Text(
      m.promptText,
      maxLines: 4,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.left,
      style: text.bodyMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: SpotColors.textPrimary,
        shadows: const [Shadow(color: Color(0xAA000000), blurRadius: 6)],
      ),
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
            path: (_showSelfie ? m.spotPath : m.selfiePath) ?? otherUrl,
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
  // am one of the people in it. A tap grows the pill downwards into the list
  // of who reacted with what, scrollable when long, Clement's call 21 Oct
  // 2026. A second tap folds it back.
  Widget _reactionBar() {
    final text = Theme.of(context).textTheme;
    final counts = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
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
    );
    // Me first, from the reactions as they stand now, then the team.
    final rows = [
      if (_myReactions.isNotEmpty)
        SpotReactor(
          name: _l10n.memberReactorsYou,
          emoji: [
            for (final emoji in kReactionEmoji)
              if (_myReactions.contains(emoji)) emoji,
          ],
        ),
      ...widget.member.reactors,
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _reactorsOpen = !_reactorsOpen),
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
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topRight,
          child: !_reactorsOpen || rows.isEmpty
              ? counts
              : Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .end,
                  children: [
                    counts,
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        children: [
                          for (final r in rows)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      r.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.labelLarge?.copyWith(
                                        fontSize: 13,
                                        color: SpotColors.pureWhite,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    r.emoji.join(' '),
                                    style: const TextStyle(fontSize: 15),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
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

  // Each rail entry grows its own width, see Unfold, so the pills open
  // leftwards out of the circles rather than the column jumping to a new
  // layout. No AnimatedSize here: it clips, and cut the count off a corner.
  Widget _grow(Widget child, double size) =>
      Padding(padding: EdgeInsets.only(right: (_railMax - size) / 2), child: child);

  // Every action in one column, pinned bottom right, bottom to top: close,
  // the comments, react, share (my own spot), More. Closed it is bare icons;
  // More turns its dots and every action grows leftwards into a pill with its
  // name, the ribbon unfolding, and delete, on my own spot only, shows beside
  // the dots. Delete lives behind More because it is one mis-tap from a photo
  // and a row that do not come back, and it carries no name for the same
  // reason: it is not an invitation.
  Widget _actionRail(MemberSpot m) {
    final l10n = _l10n;
    final rows = <Widget>[
      _grow(
        Row(
          mainAxisSize: .min,
          children: [
            if (_expanded && widget.isMine) ...[
              _RailButton(
                size: _btn,
                icon: Icons.delete_outline,
                label: l10n.memberActionDelete,
                onTap: _busy ? null : _confirmDelete,
              ),
              const SizedBox(width: 12),
            ],
            // On somebody else's spot, the same place holds the safety menu:
            // report the spot, block the player, or take them out of the crew.
            if (_expanded && !widget.isMine) ...[
              _RailButton(
                size: _btn,
                icon: Icons.flag_outlined,
                label: l10n.memberActionReport,
                onTap: _busy ? null : _openSafety,
              ),
              const SizedBox(width: 12),
            ],
            _RailButton(
              size: _btn,
              icon: Icons.more_vert,
              label: l10n.memberActionMore,
              turns: _expanded ? -0.25 : 0,
              onTap: () => setState(() => _expanded = !_expanded),
            ),
          ],
        ),
        _btn,
      ),
      // The iOS share sheet, on my own spot only: a spot photo is the crew's,
      // so a player can send their own out and not somebody else's.
      if (widget.isMine)
        _grow(
          _RailButton(
            size: _btn,
            icon: Icons.ios_share,
            label: l10n.memberActionShare,
            showLabel: _expanded,
            onTap: _sharing ? null : _share,
          ),
          _btn,
        ),
      // The private bookmark, off behind kFavoritesEnabled.
      if (kFavoritesEnabled)
        _grow(
          _RailButton(
            size: _btn,
            icon: _fav ? Icons.bookmark : Icons.bookmark_border,
            label: l10n.feedFavorites,
            showLabel: _expanded,
            iconColor: _fav ? SpotColors.bratLime : SpotColors.pureWhite,
            onTap: _toggleFavorite,
          ),
          _btn,
        ),
      // One trigger that opens a half circle of reactions, see ReactionArc
      // below. Never on your own spot.
      _grow(
        ReactionArc(
          size: _railMax,
          emojis: kReactionEmoji,
          activeReactions: _myReactions,
          counts: _reactionCounts,
          enabled: !widget.isMine,
          triggerLabel: l10n.memberActionReact,
          showLabel: _expanded,
          labelFor: (emoji) => _reactionLabel(l10n, emoji),
          onReact: _toggleReaction,
          onSweep: _sweepReact,
        ),
        _railMax,
      ),
      // Shows and hides the comments over the spot, on my own spot or
      // anyone else's: unlike reactions, commenting on your own spot is
      // allowed. The count on its corner says there is something to read.
      _grow(
        _RailButton(
          size: _railMax,
          icon: Icons.chat_bubble_outline,
          label: l10n.memberActionComments,
          showLabel: _expanded,
          badge: _comments.isEmpty ? null : '${_comments.length}',
          onTap: _toggleComments,
        ),
        _railMax,
      ),
      _grow(
        _RailButton(
          size: _btn,
          icon: Icons.close,
          label: l10n.memberActionBack,
          showLabel: _expanded,
          onTap: _busy ? null : widget.onClose,
        ),
        _btn,
      ),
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

  // The comments, over the resting spot page: they leave the rail, the
  // stickers and the other photo where they are, and sit between them. The
  // insets say where those are. While the typing bar is open the layer takes
  // the whole screen instead.
  Widget _commentsLayer(MemberSpot m) {
    // Under the owner's sticker, above the location chip and the other photo.
    // The stickers are on the right now and the comments stop short of them.
    const top = 62.0;
    final bottom =
        (_otherUrl(m) != null ? 112.0 + 12 : 0.0) +
        (m.location != null ? 30.0 + 12 : 0.0) +
        4;
    return CommentOverlay(
      comments: _comments,
      myId: supabase.auth.currentUser?.id,
      ownerId: m.playerId,
      busy: _busy,
      insets: EdgeInsets.fromLTRB(
        SpotSizes.screenPadH,
        SpotSizes.screenPadV + top,
        SpotSizes.screenPadH + _railClear,
        SpotSizes.screenPadV + bottom,
      ),
      onComposing: _setComposing,
      onPost: _postComment,
      onEdit: _editComment,
      onDelete: _deleteComment,
      onReport: _reportComment,
      reactions: _commentReactions,
      onReact: _reactToComment,
      labelFor: (emoji) => _reactionLabel(_l10n, emoji),
    );
  }

  String? _otherUrl(MemberSpot m) => _showSelfie ? m.spotUrl : m.selfieUrl;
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
    required this.path,
    required this.size,
    required this.onTap,
    required this.label,
  });

  final String url;
  // The file's path in the bucket, the key it is kept under on the phone.
  final String path;
  final double size;
  final VoidCallback onTap;
  final String label;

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
                  child: SpotImage(url: url, path: path, gapless: true),
                ),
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
// count on its corner when it has one to show. Open, its name unfolds to the
// left of the icon, see Unfold, and the icon does not move.
class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.size,
    required this.icon,
    required this.label,
    required this.onTap,
    this.showLabel = false,
    this.badge,
    this.turns = 0,
    this.iconColor = SpotColors.pureWhite,
  });

  final double size;
  final IconData icon;
  // What a screen reader says, always, and the name written beside the icon
  // while the rail is open.
  final String label;
  final bool showLabel;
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
              // A stadium of equal width and height IS a circle, so the named
              // and bare forms are one shape growing sideways.
              height: size,
              child: Material(
                color: SpotColors.stickerBlack,
                shape: const StadiumBorder(
                  side: BorderSide(
                    color: SpotColors.pureWhite,
                    width: SpotSizes.stickerBorder,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Row(
                    mainAxisSize: .min,
                    children: [
                      Unfold(
                        show: showLabel,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 18, right: 4),
                          child: Text(
                            label,
                            maxLines: 1,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: SpotColors.pureWhite,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ),
                      // The icon's own circle, so the column's centre line
                      // holds open or closed.
                      SizedBox(
                        width: size,
                        height: size,
                        child: Center(
                          child: AnimatedRotation(
                            turns: turns,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOut,
                            child: Icon(
                              icon,
                              size: size * 0.38,
                              color: iconColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (badge != null)
              Positioned(
                top: -8,
                right: -8,
                child: IgnorePointer(child: CountBadge(badge!, lime: true)),
              ),
          ],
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
