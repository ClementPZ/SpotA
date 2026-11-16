import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../comment_filter.dart';
import '../config.dart';
import '../l10n/app_localizations.dart';
import '../prompt_text.dart';
import '../member_spot.dart';
import '../theme.dart';
import 'reaction_arc.dart';

// The comments of a spot, Mix 3. They sit directly on the spot or selfie
// photo with no darkening scrim behind it, DESIGN.md: each bubble carries its
// own opaque ground, which is what keeps the photo readable without one.
//
// Two modes. At rest the comments sit over the spot page, between its other
// elements, scrollable, and the add button is the last bubble of the thread: a
// white bubble, right aligned like my own, holding the empty input label and a
// send icon. A tap on it
// opens the edit screen, the typing bar on a dark band at the bottom edge with
// the keyboard; a send or a cancel puts the spot page back. A tap on one of my
// own bubbles rewrites it.
//
// Reactions on comments since build 24. Since build 28, Clement's call 23 Oct
// 2026: a tap on somebody else's bubble opens the spot's wheel of five as a
// flat arc above it, one reaction per player per comment, the one I already
// gave ringed in lime and taken off by a second tap. A tap on my own bubble
// still rewrites it and a long press on it asks to delete it: like the
// spot, my own comment takes no reaction from me. The reactions sit under
// the bubble, a tap on one of them reacts the same, a tap on mine takes it
// off.
//
// A real thread since 9 Oct 2026: a player can post as often as they like,
// so consecutive bubbles from one author are grouped under one name and one
// avatar, and a chip marks each change of day.
class CommentOverlay extends StatefulWidget {
  const CommentOverlay({
    super.key,
    required this.comments,
    required this.myId,
    required this.ownerId,
    required this.busy,
    required this.insets,
    required this.onComposing,
    required this.onPost,
    required this.onEdit,
    required this.onDelete,
    required this.reactions,
    required this.onReact,
    required this.labelFor,
    this.onReport,
  });

  // Oldest first.
  final List<MemberComment> comments;
  // Whoever is looking at the screen, to tell my bubbles from everyone
  // else's and to offer edit and delete only on my own.
  final String? myId;
  // The spot's owner, who wears an "Author" tag in their own thread.
  final String ownerId;
  final bool busy;
  // Where the comments sit on the spot page, clear of its stickers, rail and
  // other photo, measured inside the status bar and the home indicator.
  final EdgeInsets insets;
  // The typing bar opened or closed: the spot page steps aside while it is
  // open.
  final ValueChanged<bool> onComposing;
  // The text already trimmed and checked against the wordlist and the 120
  // cap; the caller does the network round trip and reports its own
  // failure, same split as _toggleReaction in member.dart.
  final Future<void> Function(String text) onPost;
  final Future<void> Function(MemberComment comment, String text) onEdit;
  final Future<void> Function(MemberComment comment) onDelete;
  // A long press on somebody else's comment reports it. Null hides the move.
  final Future<void> Function(MemberComment comment)? onReport;
  // Comment id to voter to emoji, the live copy the spot page keeps.
  final Map<String, Map<String, String>> reactions;
  // An emoji sets my reaction on the comment, null takes it off.
  final Future<void> Function(MemberComment comment, String? emoji) onReact;
  // What a screen reader says for each emoji of the wheel.
  final String Function(String emoji) labelFor;

  @override
  State<CommentOverlay> createState() => _CommentOverlayState();
}

class _CommentOverlayState extends State<CommentOverlay> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  // The comment of mine being rewritten, set by a tap on its bubble: the
  // field then holds its text, the send button saves over it and a bin
  // appears beside the field.
  MemberComment? _editing;
  // The typing bar is open. False at rest, when only the add bubble shows.
  bool _composing = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _compose() {
    setState(() => _composing = true);
    widget.onComposing(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _edit(MemberComment c) {
    widget.onComposing(true);
    setState(() {
      _composing = true;
      _editing = c;
      _controller.value = TextEditingValue(
        text: c.text,
        selection: TextSelection.collapsed(offset: c.text.length),
      );
    });
    _focus.requestFocus();
  }

  // Back to the add button: nothing typed is kept, the keyboard goes down.
  void _stopEditing() {
    _controller.clear();
    _focus.unfocus();
    setState(() {
      _editing = null;
      _composing = false;
    });
    widget.onComposing(false);
  }

  // Somebody else's comment, held: report it, after showing the words that
  // will be reported.
  Future<void> _askReport(MemberComment c) async {
    final report = widget.onReport;
    if (report == null) return;
    final l10n = AppLocalizations.of(context)!;
    HapticFeedback.mediumImpact();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.memberReportComment),
        content: Text(c.text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.memberReportCta),
          ),
        ],
      ),
    );
    if (ok == true) await report(c);
  }

  Future<void> _askDelete(MemberComment c) async {
    final l10n = AppLocalizations.of(context)!;
    HapticFeedback.mediumImpact();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.memberCommentDeleteTitle),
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
    if (ok == true) await widget.onDelete(c);
  }

  // A tap on somebody else's bubble: the spot's wheel above it. Picking the
  // emoji I already gave takes it off, any other replaces it.
  Future<void> _openArc(
    MemberComment c,
    BuildContext bubbleContext,
    Widget bubble,
  ) async {
    final id = c.id;
    final box = bubbleContext.findRenderObject() as RenderBox?;
    if (id == null || box == null || !box.hasSize) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final byVoter = widget.reactions[id] ?? const <String, String>{};
    final counts = <String, int>{};
    for (final e in byVoter.values) {
      counts[e] = (counts[e] ?? 0) + 1;
    }
    final mine = widget.myId == null ? null : byVoter[widget.myId];
    HapticFeedback.selectionClick();
    final picked = await showCommentReactionArc(
      context,
      anchor: anchor,
      bubble: bubble,
      emojis: kReactionEmoji,
      myEmoji: mine,
      counts: counts,
      labelFor: widget.labelFor,
    );
    if (!mounted || picked == null) return;
    await widget.onReact(c, picked == mine ? null : picked);
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    final editing = _editing;
    if (text.isEmpty) {
      // An emptied field is the way out of an edit, nothing is saved.
      if (editing != null) _stopEditing();
      return;
    }
    if (containsBlockedWord(text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.memberCommentBlocked),
        ),
      );
      return;
    }
    _stopEditing();
    if (editing != null) {
      if (text != editing.text) await widget.onEdit(editing, text);
    } else {
      await widget.onPost(text);
    }
  }

  Future<void> _deleteEditing() async {
    final editing = _editing;
    if (editing == null) return;
    _stopEditing();
    await widget.onDelete(editing);
  }

  static String _dayKey(DateTime? t) => t == null
      ? ''
      : '${t.year.toString().padLeft(4, '0')}-'
          '${t.month.toString().padLeft(2, '0')}-'
          '${t.day.toString().padLeft(2, '0')}';

  // The thread as widgets, oldest first: a chip at every change of day, then
  // each run of bubbles from one author as a single group.
  List<Widget> _items(AppLocalizations l10n) {
    final items = <Widget>[];
    final comments = widget.comments;
    var i = 0;
    String? day;
    while (i < comments.length) {
      final first = comments[i];
      final key = _dayKey(first.createdAt);
      if (key.isNotEmpty && key != day) {
        day = key;
        items.add(_DayChip(label: dayLabel(key, l10n.feedToday)));
      }
      final group = <MemberComment>[first];
      i++;
      while (i < comments.length &&
          comments[i].authorId == first.authorId &&
          _dayKey(comments[i].createdAt) == key) {
        group.add(comments[i]);
        i++;
      }
      final mine = first.authorId == widget.myId;
      items.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _Group(
            comments: group,
            mine: mine,
            isOwner: first.authorId == widget.ownerId,
            authorTag: l10n.memberCommentAuthor,
            editing: _editing,
            // A bubble still waiting for its id cannot be edited yet.
            onEdit: mine && !widget.busy ? _edit : null,
            onLongPress: widget.busy
                ? null
                : (mine
                    ? _askDelete
                    : (widget.onReport == null ? null : _askReport)),
            onPick: !mine && !widget.busy ? _openArc : null,
            myId: widget.myId,
            reactions: widget.reactions,
            onReact: mine || widget.busy ? null : widget.onReact,
          ),
        ),
      );
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final text = Theme.of(context).textTheme;
    final items = _items(l10n);
    if (!_composing) {
      // Newest at the bottom like a real thread, so the list is reversed and
      // fed back to front: the add bubble first, it follows the last comment.
      return SafeArea(
        child: Padding(
          padding: widget.insets,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: ListView(
              reverse: true,
              shrinkWrap: true,
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              children: [
                _AddBubble(
                  hint: l10n.memberCommentHint,
                  label: l10n.memberCommentAdd,
                  onTap: widget.busy ? null : _compose,
                ),
                ...items.reversed,
              ],
            ),
          ),
        ),
      );
    }
    final bottom = MediaQuery.of(context).padding.bottom;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SpotSizes.screenPadH,
              ),
              child: items.isEmpty
                  ? Center(
                      // A chip of its own, not bare text: there is no scrim
                      // behind this stack, so the line needs a ground.
                      child: _DayChip(label: l10n.memberCommentEmpty),
                    )
                  : ListView(
                      reverse: true,
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      children: items.reversed.toList(),
                    ),
            ),
          ),
          // Close, on the photo just above send and aligned with it. It
          // leaves the typing bar and saves nothing.
          Padding(
            padding: const EdgeInsets.only(
              right: SpotSizes.screenPadH,
              bottom: 12,
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: _BarButton(
                icon: Icons.close,
                label: _editing != null
                    ? l10n.memberCommentCancelEdit
                    : l10n.memberCommentCancel,
                lime: false,
                onTap: widget.busy ? null : _stopEditing,
              ),
            ),
          ),
          // The typing bar, on a dark band on the bottom edge.
          Container(
            color: SpotColors.background,
            padding: EdgeInsets.fromLTRB(
              SpotSizes.screenPadH,
              14,
              SpotSizes.screenPadH,
              bottom + 14,
            ),
            child: Row(
              children: [
                if (_editing != null) ...[
                  _BarButton(
                    icon: Icons.delete_outline,
                    label: l10n.memberCommentDelete,
                    lime: false,
                    onTap: widget.busy ? null : _deleteEditing,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                      color: SpotColors.surfaceDark,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: SpotColors.violetSoft.withValues(alpha: 0.5),
                      ),
                    ),
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      maxLength: 120,
                      maxLines: 1,
                      textCapitalization: TextCapitalization.sentences,
                      style: text.bodyMedium?.copyWith(fontSize: 14),
                      cursorColor: SpotColors.bratLime,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        counterText: '',
                        hintText: l10n.memberCommentHint,
                        hintStyle: text.bodyMedium?.copyWith(
                          fontSize: 14,
                          color: SpotColors.textLabel,
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _BarButton(
                  // A check while a comment of mine is being rewritten, the
                  // plane for a new one.
                  icon: _editing != null ? Icons.check : Icons.send,
                  label: l10n.memberCommentPost,
                  lime: true,
                  onTap: widget.busy ? null : _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// The add button, the last bubble of the thread, on the right like mine: white, the empty input label
// and a send icon, inviting a tap. It looks like the field it opens.
class _AddBubble extends StatelessWidget {
  const _AddBubble({
    required this.hint,
    required this.label,
    required this.onTap,
  });

  final String hint;
  // What a screen reader says.
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? 0.4 : 1,
            child: Container(
              constraints: const BoxConstraints(maxWidth: _Group._maxWidth),
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              decoration: BoxDecoration(
                color: SpotColors.pureWhite,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
                border: Border.all(
                  color: SpotColors.stickerBlack,
                  width: SpotSizes.stickerBorder,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x59000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: .min,
                children: [
                  Flexible(
                    child: Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        fontSize: 14,
                        color: SpotColors.textLabel,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      color: SpotColors.bratLime,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.send,
                      size: 15,
                      color: SpotColors.stickerBlack,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// A stable soft colour per member, for the avatar and the name above their
// bubbles. Keyed on the id, so a player keeps theirs from one spot to the
// next and across reloads.
Color _memberColor(String id) {
  const palette = [
    Color(0xFFE8C99A),
    Color(0xFFB79BFF),
    Color(0xFF9AE8C9),
    Color(0xFF9AB4E8),
    Color(0xFFF2A6C8),
    Color(0xFFE8E29A),
  ];
  return palette[id.hashCode.abs() % palette.length];
}

String _clock(DateTime? t) => t == null
    ? ''
    : '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';

// A small dark chip centred in the thread: the day, or the empty state.
class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: SpotColors.background,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label.toUpperCase(),
            style: text.labelSmall?.copyWith(
              fontSize: 10,
              color: SpotColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// One author's run of bubbles. Everyone else's sit left under their name,
// beside a round avatar in their colour; mine sit right in violet with the
// sticker border, no name and no avatar.
class _Group extends StatelessWidget {
  const _Group({
    required this.comments,
    required this.mine,
    required this.isOwner,
    required this.authorTag,
    required this.editing,
    required this.myId,
    required this.reactions,
    this.onEdit,
    this.onLongPress,
    this.onPick,
    this.onReact,
  });

  final List<MemberComment> comments;
  final bool mine;
  final bool isOwner;
  final String authorTag;
  final MemberComment? editing;
  final String? myId;
  final Map<String, Map<String, String>> reactions;
  // Tap one of my own bubbles to rewrite it. Null on everyone else's.
  final ValueChanged<MemberComment>? onEdit;
  // Long press one of my own bubbles to delete it. Null on everyone else's.
  final ValueChanged<MemberComment>? onLongPress;
  // Tap somebody else's bubble to react: the bubble's own context, to place
  // the wheel, and the bubble itself, to light it over the dim. Null on mine.
  final void Function(MemberComment comment, BuildContext context, Widget bubble)?
  onPick;
  // A tap on a reaction under a bubble.
  final Future<void> Function(MemberComment comment, String? emoji)? onReact;

  static const double _maxWidth = 262;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (mine) {
      return Column(
        crossAxisAlignment: .end,
        children: [
          for (var i = 0; i < comments.length; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            GestureDetector(
              onTap: comments[i].id == null || onEdit == null
                  ? null
                  : () => onEdit!(comments[i]),
              onLongPress: comments[i].id == null || onLongPress == null
                  ? null
                  : () => onLongPress!(comments[i]),
              child: _bubble(text, comments[i], first: false),
            ),
            _reactionRow(text, comments[i]),
          ],
        ],
      );
    }
    final color = _memberColor(comments.first.authorId);
    return Row(
      crossAxisAlignment: .end,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: SpotColors.stickerBlack,
              width: SpotSizes.stickerBorder,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: SpotColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    Flexible(
                      child: Text(
                        comments.first.displayName.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(
                          fontSize: 10,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                    if (isOwner) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: SpotColors.bratLime.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          authorTag.toUpperCase(),
                          style: text.labelSmall?.copyWith(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: SpotColors.bratLime,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              for (var i = 0; i < comments.length; i++) ...[
                const SizedBox(height: 4),
                Builder(
                  builder: (bubbleContext) {
                    final bubble = _bubble(text, comments[i], first: i == 0);
                    return GestureDetector(
                      onTap: comments[i].id == null || onPick == null
                          ? null
                          : () => onPick!(comments[i], bubbleContext, bubble),
                      child: bubble,
                    );
                  },
                ),
                _reactionRow(text, comments[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // The reactions under a bubble, one chip per emoji with its count, mine
  // ringed in lime. A tap on mine takes it off, a tap on another sets mine
  // to the same. Nothing when the comment has none.
  Widget _reactionRow(TextTheme text, MemberComment c) {
    final id = c.id;
    final byVoter = id == null ? null : reactions[id];
    if (byVoter == null || byVoter.isEmpty) return const SizedBox.shrink();
    final counts = <String, int>{};
    for (final e in byVoter.values) {
      counts[e] = (counts[e] ?? 0) + 1;
    }
    final myEmoji = myId == null ? null : byVoter[myId];
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final e in counts.entries)
            GestureDetector(
              onTap: onReact == null
                  ? null
                  : () => onReact!(c, e.key == myEmoji ? null : e.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: SpotColors.stickerBlack,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: e.key == myEmoji
                        ? SpotColors.bratLime
                        : SpotColors.pureWhite,
                    width: 1.5,
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    text: e.key,
                    style: const TextStyle(fontSize: 13),
                    children: [
                      if (e.value > 1)
                        TextSpan(
                          text: ' ${e.value}',
                          style: text.labelLarge?.copyWith(
                            fontSize: 11,
                            color: e.key == myEmoji
                                ? SpotColors.bratLime
                                : SpotColors.pureWhite,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // One bubble, its time small behind the text. The tail corner is the one
  // that stays square: bottom right on mine, top left on the first of
  // somebody else's run, none on the bubbles that follow it.
  Widget _bubble(TextTheme text, MemberComment c, {required bool first}) {
    const round = Radius.circular(18);
    const tail = Radius.circular(4);
    final time = _clock(c.createdAt);
    return Container(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      padding: EdgeInsets.symmetric(horizontal: 13, vertical: mine ? 8 : 9),
      decoration: BoxDecoration(
        // White for everyone, the black sticker edge on every bubble, lime
        // while mine is the one being rewritten.
        color: SpotColors.pureWhite,
        border: Border.all(
          color: identical(editing, c)
              ? SpotColors.bratLime
              : SpotColors.stickerBlack,
          width: SpotSizes.stickerBorder,
        ),
        borderRadius: mine
            ? const BorderRadius.only(
                topLeft: round,
                topRight: round,
                bottomLeft: round,
                bottomRight: tail,
              )
            : BorderRadius.only(
                topLeft: first ? tail : round,
                topRight: round,
                bottomLeft: round,
                bottomRight: round,
              ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Text.rich(
        TextSpan(
          text: c.text,
          style: text.bodyMedium?.copyWith(
            fontSize: 14,
            height: 1.35,
            color: SpotColors.stickerBlack,
          ),
          children: [
            if (time.isNotEmpty)
              TextSpan(
                text: '   $time',
                style: text.labelSmall?.copyWith(
                  fontSize: 10,
                  letterSpacing: 0,
                  color: SpotColors.textLabel,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// A 52 disc of the typing bar: lime with the sticker border to send, dark
// with a hairline for the bin.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.label,
    required this.lime,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool lime;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Material(
            color: lime ? SpotColors.bratLime : SpotColors.surfaceDark,
            shape: CircleBorder(
              side: lime
                  ? const BorderSide(
                      color: SpotColors.stickerBlack,
                      width: SpotSizes.stickerBorder,
                    )
                  : BorderSide(
                      color: SpotColors.pureWhite.withValues(alpha: 0.3),
                    ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Icon(
                icon,
                size: 20,
                color: lime ? SpotColors.stickerBlack : SpotColors.pureWhite,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
