import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'slay_burst.dart';

// Something that unfolds sideways towards its right edge and folds back the
// same way: the width and the opacity run on one clock in both directions, so
// closing is as gradual as opening. The child is always built, which is what
// lets it keep its text while it folds.
class Unfold extends StatelessWidget {
  const Unfold({super.key, required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: show ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: child,
      builder: (context, v, child) => v == 0
          ? const SizedBox.shrink()
          : ClipRect(
              child: Align(
                alignment: Alignment.centerRight,
                widthFactor: v,
                child: Opacity(opacity: v, child: child),
              ),
            ),
    );
  }
}

// The small count that rides a button's corner: lime with a black edge on
// the rail, black with a white edge on a reaction.
class CountBadge extends StatelessWidget {
  const CountBadge(this.label, {super.key, required this.lime});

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
// Facebook/Messenger reaction-picker pattern. Only the spot page uses it:
// nowhere else in the app puts an interactive rail over a full-screen photo,
// the crew page only ever shows reaction COUNTS under a card (read-only, no
// tap).
//
// Mix 3: the trigger is a lime disc, the choices are white discs carrying
// the crew's count on their corner, lime edged when the choice is mine, and
// the photo dims behind the open arc.
class ReactionArc extends StatefulWidget {
  const ReactionArc({
    super.key,
    required this.size,
    required this.emojis,
    required this.activeReactions,
    required this.counts,
    required this.enabled,
    required this.triggerLabel,
    this.showLabel = false,
    required this.labelFor,
    required this.onReact,
    required this.onSweep,
  });

  // The trigger's diameter, the same as every other button of the rail.
  final double size;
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
  // The name unfolds on a pill under the trigger while the rail is open.
  final bool showLabel;
  final String Function(String emoji) labelFor;
  final ValueChanged<String> onReact;
  // The hidden sweep ended on this emoji.
  final ValueChanged<String> onSweep;

  @override
  State<ReactionArc> createState() => _ReactionArcState();
}

class _ReactionArcState extends State<ReactionArc>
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

  // The sweep: a thumb dragged over the choices from the lowest one upwards,
  // in order, sets off an explosion of the choice it ends on, for the top one
  // (slay) the moment it touches it, for fire and love eyes when it lifts
  // there. _sweepNext is the choice the thumb has to reach next, counting down
  // from the bottom.
  late int _sweepNext = widget.emojis.length - 1;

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
  // anticlockwise): the half circle from facing - 90 to facing + 90. The rail
  // is a column at the right edge, so it always faces due left.
  static const double _facing = math.pi;
  double _angle(int index) {
    final n = widget.emojis.length;
    return _facing - math.pi / 2 + math.pi * index / (n - 1);
  }

  @override
  void didUpdateWidget(ReactionArc oldWidget) {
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

  Offset _centre(int index) {
    final a = _angle(index);
    return Offset(
      _cx + math.cos(a) * _radius,
      _cy - math.sin(a) * _radius,
    );
  }

  // The thumb is at `p`, in the arc's box. It has to touch the choices from
  // the lowest to the top one, in order, without lifting: miss one and the
  // sweep starts over from the bottom.
  void _sweep(Offset p) {
    if (!_isOpen) return;
    final n = widget.emojis.length;
    for (var i = 0; i < n; i++) {
      if ((p - _centre(i)).distance > _item / 2 + 8) continue;
      if (i == _sweepNext) {
        HapticFeedback.selectionClick();
        if (i == 0) {
          _sweepNext = n - 1;
          _fireSweep(0);
        } else {
          _sweepNext--;
        }
      } else if (i == n - 1) {
        _sweepNext = n - 2;
      } else if (i < _sweepNext) {
        _sweepNext = n - 1;
      }
      return;
    }
  }

  void _fireSweep(int index) {
    showSlayBurst(context, emoji: widget.emojis[index]);
    widget.onSweep(widget.emojis[index]);
  }

  // The thumb lifted. Having climbed in order to fire or love eyes is a sweep
  // of that one, anywhere lower is just a drag.
  void _endSweep() {
    final n = widget.emojis.length;
    final reached = _sweepNext + 1;
    _sweepNext = n - 1;
    if (reached >= 1 && reached <= 2) _fireSweep(reached);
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
                  child: CountBadge('$count', lime: false),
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
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (d) {
            _sweepNext = count - 1;
            _sweep(d.localPosition);
          },
          onPanUpdate: (d) => _sweep(d.localPosition),
          onPanEnd: (_) => _endSweep(),
          onPanCancel: () => _sweepNext = count - 1,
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
          child: Stack(
            alignment: Alignment.centerRight,
            children: [
              // The name sits on a pill that runs under the disc, so the lime
              // trigger stays the one anchor the arc is measured from.
              Unfold(
                show: widget.showLabel,
                child: Container(
                  height: 52,
                  margin: EdgeInsets.only(right: widget.size / 2),
                  padding: EdgeInsets.only(
                    left: 18,
                    right: widget.size / 2 + 10,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: SpotColors.stickerBlack,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: SpotColors.pureWhite,
                      width: SpotSizes.stickerBorder,
                    ),
                  ),
                  child: Text(
                    widget.triggerLabel,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: SpotColors.pureWhite,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              CompositedTransformTarget(
                link: _link,
                child: _triggerDisc(open: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
