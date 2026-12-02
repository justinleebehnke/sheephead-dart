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

  static const cardWidth = 60.0;

  static const _rest = {
    TableSide.me: Alignment(0, 0.55),
    TableSide.left: Alignment(-0.5, 0),
    TableSide.across: Alignment(0, -0.55),
    TableSide.right: Alignment(0.5, 0),
  };

  static const _edge = {
    TableSide.me: Alignment(0, 1.6),
    TableSide.left: Alignment(-1.6, 0),
    TableSide.across: Alignment(0, -1.6),
    TableSide.right: Alignment(1.6, 0),
  };

  @override
  Widget build(BuildContext context) {
    final isReduced = MediaQuery.of(context).disableAnimations;
    Duration ms(int n) => isReduced ? Duration.zero : Duration(milliseconds: n);
    final winner = this.winner;
    final hold = isReduced ? null : sweepAfter;
    const sweepTime = 500;
    final holdMs = hold?.inMilliseconds ?? 0;
    final sweepStart = holdMs <= sweepTime ? 0.0 : 1 - sweepTime / holdMs;
    final blindTo = this.blindTo;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (isBlindShown)
          for (final dx in const [-0.12, 0.12])
            Align(
              key: ValueKey('blind-$dx'),
              alignment: Alignment(dx, 0),
              child: const _CardBack(key: Key('blind-card')),
            ),
        if (blindTo != null)
          _Slide(
            key: ValueKey('blind-to-$blindTo'),
            from: Alignment.center,
            to: _edge[blindTo]!,
            duration: ms(700),
            isFading: true,
            child: const _CardBack(key: Key('blind-card')),
          ),
        // Each card keeps its own widget while it is on the table, keyed by
        // who played what, so a new card or a won trick never replays the
        // cards already there.
        for (final MapEntry(key: side, value: card) in cards.entries)
          Align(
            key: ValueKey('played-${side.name}-${card.label}'),
            alignment: _rest[side]!,
            child: _Slide(
              from: _edge[side]!,
              to: Alignment.center,
              duration: ms(300),
              child: TweenAnimationBuilder<double>(
                // Starts when the trick is won: hold the card for the
                // player's chosen time, going to the winner only at its end.
                key: ValueKey('sweep-$winner-$hold'),
                tween: Tween(begin: 0, end: 1),
                duration: winner == null || hold == null ? Duration.zero : hold,
                child: CardWidget(
                  card,
                  key: Key('played-${side.name}'),
                  width: cardWidth,
                ),
                builder: (context, sweep, child) {
                  final t = winner == null || hold == null
                      ? 0.0
                      : Interval(
                          sweepStart,
                          1,
                          curve: Curves.easeIn,
                        ).transform(sweep);
                  final to = winner == null ? _rest[side]! : _edge[winner]!;
                  final from = _rest[side]!;
                  return FractionalTranslation(
                    // In card sizes, as the slide in is.
                    translation: Offset(
                      (to.x - from.x) * 3 * t,
                      (to.y - from.y) * 3 * t,
                    ),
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

/// Slides its child in once, from [from] to [to].
class _Slide extends StatelessWidget {
  const _Slide({
    super.key,
    required this.from,
    required this.to,
    required this.duration,
    required this.child,
    this.isFading = false,
  });
  final Alignment from;
  final Alignment to;
  final Duration duration;
  final bool isFading;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: duration,
    curve: Curves.easeOut,
    child: child,
    builder: (context, t, child) => FractionalTranslation(
      // Measured in card sizes: from a few cards off, to its place.
      translation: Offset(
        (from.x - to.x) * 3 * (1 - t),
        (from.y - to.y) * 3 * (1 - t),
      ),
      child: Opacity(opacity: isFading ? 1 - t : 1, child: child),
    ),
  );
}

class _CardBack extends StatelessWidget {
  const _CardBack({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: TrickCenter.cardWidth,
    height: TrickCenter.cardWidth * 1.4,
    decoration: BoxDecoration(
      color: const Color(0xFF0D47A1),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.white, width: 2),
    ),
  );
}
