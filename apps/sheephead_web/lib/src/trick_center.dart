import 'package:flutter/material.dart' hide Card;
import 'package:sheephead_engine/sheephead_engine.dart';

import 'card_widget.dart';

/// Where a player sits, as the viewer sees the table.
enum TableSide { me, left, across, right }

/// The middle of the table, told with cards rather than words: each played
/// card slides in from its player's side and rests in front of them; a
/// finished trick sweeps off toward whoever took it; the blind waits face
/// down in the middle while players pick, then slides to the picker.
class TrickCenter extends StatelessWidget {
  const TrickCenter({
    super.key,
    required this.cards,
    this.winner,
    this.isBlindShown = false,
    this.blindTo,
    this.sweepAfter,
    this.ledBy,
    this.highlighted,
    this.onTap,
    this.isHintShown = true,
  });

  /// How long a finished trick stays in place: the cards go to the winner
  /// in its last moment. Null keeps them in place until the next frame.
  final Duration? sweepAfter;

  /// The cards on the table, by who played them.
  final Map<TableSide, Card> cards;

  /// Who took the trick, once it is finished: the cards go to them.
  final TableSide? winner;

  /// The blind is still in the middle, waiting for a picker.
  final bool isBlindShown;

  /// The blind was just picked, by this player: it slides to them.
  final TableSide? blindTo;

  /// Whose card is marked as the one led; null for no mark.
  final TableSide? ledBy;

  /// Whose card is ringed, as the answer in a drill.
  final TableSide? highlighted;

  /// Called with the side whose card is tapped, when cards can be tapped.
  final void Function(TableSide side)? onTap;

  /// False in a drill, where the trump star would give the answer away.
  final bool isHintShown;

  /// The largest a card on the table gets; smaller when space is short.
  static const maxCardWidth = 120.0;

  /// Below this the cross's cards are hard to read, so they stagger.
  static const _smallestCrossCard = 60.0;

  /// Which way each player sits from the middle.
  static const _toward = {
    TableSide.me: Offset(0, 1),
    TableSide.left: Offset(-1, 0),
    TableSide.across: Offset(0, -1),
    TableSide.right: Offset(1, 0),
  };

  /// The card size for a space: four cards in a cross, never touching, or
  /// staggered where the cross's would be too small (see [_isStaggered]).
  static double cardWidthFor(Size box) {
    final w = _isStaggered(box) ? _staggeredWidth(box) : _crossWidth(box);
    return w < 0 ? 0 : w;
  }

  /// Across, the cross is 3.2 cards wide; down, two cards and a gap tall.
  static double _crossWidth(Size box) => [
    maxCardWidth,
    box.width / 3.3,
    box.height / (1.4 * 2.2),
  ].reduce((a, b) => a < b ? a : b);

  /// Staggered for a wide, short space: the across card a little right and
  /// up, the player's own a little left and down, side by side; left and
  /// right further out. 4.3 cards wide, 1.5 cards tall.
  static double _staggeredWidth(Size box) => [
    maxCardWidth,
    box.width / 4.4,
    box.height / (1.4 * 1.55),
  ].reduce((a, b) => a < b ? a : b);

  /// Only where the cross would make cards too small to read: elsewhere the
  /// cross keeps each card in front of its player.
  static bool _isStaggered(Size box) =>
      _crossWidth(box) < _smallestCrossCard &&
      _staggeredWidth(box) > _crossWidth(box);

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _cross(context, box.biggest));

  Widget _cross(BuildContext context, Size box) {
    final isReduced = MediaQuery.of(context).disableAnimations;
    Duration ms(int n) => isReduced ? Duration.zero : Duration(milliseconds: n);
    final w = cardWidthFor(box);
    final h = w * 1.4;
    final center = box.center(Offset.zero);
    // Left and right sit a card and a gap from the middle; me and across
    // sit far enough down and up that the four never touch.
    final isStaggered = _isStaggered(box);
    Offset restOf(TableSide side) {
      final d = _toward[side]!;
      if (!isStaggered) {
        return center + Offset(d.dx * w * 1.1, d.dy * h * 0.58);
      }
      // Across up and right, me down and left, side by side, pushed as far
      // up and down as the space allows; left and right spread out toward
      // their seats, so the four read as a cross, not a row.
      final up = [
        (box.height - h) / 2,
        h * 0.25,
      ].reduce((a, b) => a > b ? a : b);
      final out = [
        box.width / 2 - w * 0.6,
        w * 2.6,
      ].reduce((a, b) => a < b ? a : b);
      return center +
          switch (side) {
            TableSide.across => Offset(w * 0.55, -up),
            TableSide.me => Offset(-w * 0.55, up),
            TableSide.left => Offset(-out, 0),
            TableSide.right => Offset(out, 0),
          };
    }

    final winner = this.winner;
    final hold = isReduced ? null : sweepAfter;
    const sweepTime = 500;
    final holdMs = hold?.inMilliseconds ?? 0;
    final sweepStart = holdMs <= sweepTime ? 0.0 : 1 - sweepTime / holdMs;
    final blindTo = this.blindTo;
    Widget at(Offset middle, Key key, Widget child) => Positioned(
      key: key,
      left: middle.dx - w / 2,
      top: middle.dy - h / 2,
      width: w,
      height: h,
      child: child,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (isBlindShown)
          for (final dx in const [-0.55, 0.55])
            at(
              center + Offset(dx * w, 0),
              ValueKey('blind-$dx'),
              _CardBack(key: const Key('blind-card'), width: w),
            ),
        if (blindTo != null)
          at(
            center,
            ValueKey('blind-to-$blindTo'),
            _Slide(
              from: Offset.zero,
              to: _toward[blindTo]! * (box.longestSide / 2),
              duration: ms(700),
              isFading: true,
              child: _CardBack(key: const Key('blind-card'), width: w),
            ),
          ),
        // Each card keeps its own widget while it is on the table, keyed by
        // who played what, so a new card or a won trick never replays the
        // cards already there.
        for (final MapEntry(key: side, value: card) in cards.entries)
          at(
            restOf(side),
            ValueKey('played-${side.name}-${card.label}'),
            _Slide(
              from: _toward[side]! * (w * 3),
              to: Offset.zero,
              duration: ms(300),
              child: TweenAnimationBuilder<double>(
                // Starts when the trick is won: hold the card for the
                // player's chosen time, going to the winner only at its end.
                key: ValueKey('sweep-$winner-$hold'),
                tween: Tween(begin: 0, end: 1),
                duration: winner == null || hold == null ? Duration.zero : hold,
                child: _Marked(
                  isLed: side == ledBy,
                  isHighlighted: side == highlighted,
                  child: CardWidget(
                    card,
                    key: Key('played-${side.name}'),
                    width: w,
                    isHintShown: isHintShown,
                    onTap: switch (onTap) {
                      null => null,
                      final tap => () => tap(side),
                    },
                  ),
                ),
                builder: (context, sweep, child) {
                  final t = winner == null || hold == null
                      ? 0.0
                      : Interval(
                          sweepStart,
                          1,
                          curve: Curves.easeIn,
                        ).transform(sweep);
                  final away = winner == null
                      ? Offset.zero
                      : center +
                            _toward[winner]! * (box.longestSide / 2) -
                            restOf(side);
                  return Transform.translate(
                    offset: away * t,
                    child: Opacity(opacity: 1 - t, child: child),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// A card with a "Led" tag, a ring around it, both or neither.
class _Marked extends StatelessWidget {
  const _Marked({
    required this.isLed,
    required this.isHighlighted,
    required this.child,
  });
  final bool isLed;
  final bool isHighlighted;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isLed && !isHighlighted) return child;
    final colors = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        child,
        if (isHighlighted)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber, width: 5),
                ),
              ),
            ),
          ),
        if (isLed)
          Positioned(
            left: 0,
            right: 0,
            bottom: -6,
            child: IgnorePointer(
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'Led',
                      style: TextStyle(
                        color: colors.onPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Moves its child once, by pixels, from [from] to [to].
class _Slide extends StatelessWidget {
  const _Slide({
    required this.from,
    required this.to,
    required this.duration,
    required this.child,
    this.isFading = false,
  });
  final Offset from;
  final Offset to;
  final Duration duration;
  final bool isFading;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: duration,
    curve: Curves.easeOut,
    child: child,
    builder: (context, t, child) => Transform.translate(
      offset: Offset.lerp(from, to, t)!,
      child: Opacity(opacity: isFading ? 1 - t : 1, child: child),
    ),
  );
}

class _CardBack extends StatelessWidget {
  const _CardBack({super.key, required this.width});
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: width * 1.4,
    decoration: BoxDecoration(
      color: const Color(0xFF0D47A1),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.white, width: 2),
    ),
  );
}
