import 'package:flutter/material.dart';

import '../comment_filter.dart';
import '../l10n/app_localizations.dart';
import '../screens/member.dart';
import '../theme.dart';
import 'round_action.dart';

// The comment thread, V2 session 9. It sits directly on the spot or
// selfie photo with no darkening scrim behind it, a deliberate break from
// every other overlay in this app, worth a line in DESIGN.md once this
// ships. Each bubble carries its own background, filled or translucent,
// which is what keeps the photo readable without one.
//
// One comment per player per spot: the list the caller hands in already
// holds at most one entry per authorId, the upsert in member.dart is what
// makes that true.
class CommentOverlay extends StatefulWidget {
  const CommentOverlay({
    super.key,
    required this.comments,
    required this.myId,
    required this.busy,
    required this.onPost,
    required this.onDelete,
    required this.onClose,
  });

  final List<MemberComment> comments;
  // Whoever is looking at the screen, to tell my bubble from everyone
  // else's and to offer delete only on my own.
  final String? myId;
  final bool busy;
  // The text already trimmed and checked against the wordlist and the 120
  // cap; the caller does the network round trip and reports its own
  // failure, same split as _toggleReaction and _toggleFavorite in
  // member.dart.
  final Future<void> Function(String text) onPost;
  final Future<void> Function() onDelete;
  // Leaves the thread. The typing bar takes the bottom edge while it is open,
  // where the spot page's own rail normally sits, so the way out lives here.
  final VoidCallback onClose;

  @override
  State<CommentOverlay> createState() => _CommentOverlayState();
}

class _CommentOverlayState extends State<CommentOverlay> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  // True once I tapped my own bubble: the field then holds its text and the
  // send button saves over it. The upsert in member.dart already replaces my
  // one comment, so editing needs nothing on the server side.
  bool _editing = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _edit(MemberComment c) {
    setState(() {
      _editing = true;
      _controller.value = TextEditingValue(
        text: c.text,
        selection: TextSelection.collapsed(offset: c.text.length),
      );
    });
    _focus.requestFocus();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    if (containsBlockedWord(text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.memberCommentBlocked),
        ),
      );
      return;
    }
    _controller.clear();
    setState(() => _editing = false);
    await widget.onPost(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        Expanded(
          child: widget.comments.isEmpty
              ? Center(
                  // A chip of its own, not bare text: there is no scrim
                  // behind this stack, so the line needs a ground.
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: SpotColors.surfaceDark,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      l10n.memberCommentEmpty,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: SpotColors.textMuted,
                      ),
                    ),
                  ),
                )
              // Newest at the bottom like a real thread. comments arrives
              // oldest first (member.dart keeps insertion order), so a
              // reversed ListView reads it back to front.
              : ListView.builder(
                  reverse: true,
                  itemCount: widget.comments.length,
                  itemBuilder: (_, i) {
                    final c = widget.comments[widget.comments.length - 1 - i];
                    final mine = c.authorId == widget.myId;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _Bubble(
                        comment: c,
                        mine: mine,
                        onEdit: mine && !widget.busy ? () => _edit(c) : null,
                        onDelete: mine && !widget.busy ? widget.onDelete : null,
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 8),
        // The typing bar, on the bottom edge: leave, field, send.
        Row(
          crossAxisAlignment: .center,
          children: [
            RoundAction(
              icon: Icons.close,
              semanticLabel: l10n.memberActionBack,
              onTap: widget.onClose,
              size: 44,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                maxLength: 120,
                maxLines: 1,
                style: const TextStyle(color: SpotColors.pureWhite),
                decoration:
                    spotInputDecoration(
                      context,
                      hint: l10n.memberCommentHint,
                    ).copyWith(
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: 8),
            RoundAction(
              // A check while a comment of mine is being rewritten, the
              // plane for a new one.
              icon: _editing ? Icons.check : Icons.send,
              semanticLabel: l10n.memberCommentPost,
              onTap: widget.busy ? null : _submit,
              activeColor: SpotColors.bratLime,
              fillWhenActive: true,
              size: 44,
            ),
          ],
        ),
      ],
    );
  }
}

// One bubble. Mine right aligned in lime with dark text, the CTA colours
// (SpotButton), everyone else's left aligned in the same translucent black
// the rest of this screen's chips already use (_locationChip, _reactionChip
// in member.dart), so a stranger's bubble reads as one more chip on the
// photo rather than a new surface.
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.comment,
    required this.mine,
    this.onEdit,
    this.onDelete,
  });

  final MemberComment comment;
  final bool mine;
  // Tap my own bubble to rewrite it. Null on everyone else's.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        // Opaque both ways, so a bubble reads as its own object whatever
        // the photo behind it. Everyone else's gets a hairline edge to lift
        // it off a dark photo.
        color: mine ? SpotColors.bratLime : SpotColors.surfaceButton,
        border: mine
            ? null
            : Border.all(color: SpotColors.pureWhite.withValues(alpha: 0.18)),
        // The tail corner, bottom right for mine and bottom left for
        // everyone else's, is the one that stays square: the classic chat
        // bubble shape, built from four independent radii rather than a
        // second asset.
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(mine ? 16 : 4),
          bottomRight: Radius.circular(mine ? 4 : 16),
        ),
      ),
      child: Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        children: [
          if (!mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                comment.displayName,
                style: text.bodySmall?.copyWith(
                  color: SpotColors.bratLime,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          Text(
            comment.text,
            style: text.bodyMedium?.copyWith(
              color: mine ? SpotColors.blackBrat : SpotColors.pureWhite,
            ),
          ),
        ],
      ),
    );

    return Row(
      mainAxisAlignment: mine ? .end : .start,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.72,
            ),
            child: GestureDetector(onTap: onEdit, child: bubble),
          ),
        ),
        if (onDelete != null) ...[
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: AppLocalizations.of(context)!.memberCommentDelete,
            child: GestureDetector(
              onTap: onDelete,
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.close, size: 16, color: SpotColors.textMuted),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
