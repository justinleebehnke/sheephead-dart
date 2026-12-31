import '../../card.dart';
import '../../game_config.dart';
import '../../trump_evaluator.interface.dart';
import '../principles/pick_counter.interface.dart';
import 'bury_judge.interface.dart';

/// Buries the way the strategy guide does: keep as much trump as possible,
/// leave the fail cards in as few suits as possible, and bank the most
/// valuable, lowest-ranking cards. When a trump has to go, it is the richest
/// of those that do nearly the same work (v23). Chops when the six cards kept reach
/// [chopCounts] on the pick count (v19), by the seat the picker chose in.
class BuryJudge implements IBuryJudge {
  const BuryJudge(
    this._config,
    this._trump,
    this._counter, {
    this.chopCounts = const [31, 33, 32, 31],
    this.aceKeepWorth = 12,
  });

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final IPickCounter _counter;

  /// The count the kept cards need to chop, by the picker's seat (first
  /// to choose, second, third, last). Fitted to chops played out both ways.
  final List<int> chopCounts;

  /// What keeping a fail ace is worth against burying it: more than its 11
  /// points, because an ace can take a trick of its own. Tuned by duel.
  final int aceKeepWorth;

  @override
  int score(List<Card> pair, List<Card> hand) {
    final kept = [
      for (final c in hand)
        if (!pair.contains(c)) c,
    ];
    var score = 0;
    for (final card in pair) {
      if (card == _config.partnerCard) score -= 1000;
      if (_trump.isTrump(card)) {
        // Among near-equals only the points differ, so the richest goes.
        final weakest = _nearEquals(card, hand).last;
        score -= 100 + (_trump.trumpRank(weakest) ?? 0);
      }
      score += _trump.cardPoints(card);
      // An ace wins tricks of its own; a low card never will.
      if (card.rank == Rank.ace && !_trump.isTrump(card)) score -= aceKeepWorth;
    }
    final suits = {
      for (final c in kept)
        if (!_trump.isTrump(c)) c.suit,
    };
    return score - 15 * suits.length;
  }

  @override
  List<Card> weakest(List<Card> pair, List<Card> hand) {
    final low = <Card>{};
    for (final card in pair) {
      low.add(_nearEquals(card, hand).lastWhere((c) => !low.contains(c)));
    }
    return [
      for (final c in hand)
        if (low.contains(c)) c,
    ];
  }

  /// The held trump that do nearly the same work as [card], strongest
  /// first, [card] included: every trump below the jacks (the points are
  /// worth more than the rank there; see `AI_PRINCIPLES.md`, v23), or the
  /// higher ones with nobody else's trump between. The partner card and
  /// fail cards stand alone.
  List<Card> _nearEquals(Card card, List<Card> hand) {
    if (!_trump.isTrump(card) || card == _config.partnerCard) return [card];
    final order = _config.trumpOrder;
    final firstLow = order.lastIndexWhere((c) => c.rank == Rank.jack) + 1;
    final at = order.indexOf(card);
    var from = firstLow, to = order.length;
    if (at < firstLow) {
      from = at;
      to = at + 1;
      while (from > 0 && hand.contains(order[from - 1])) {
        from--;
      }
      while (to < firstLow && hand.contains(order[to])) {
        to++;
      }
    }
    return [
      for (final c in order.sublist(from, to))
        if (hand.contains(c) && c != _config.partnerCard) c,
    ];
  }

  @override
  int chopCount(List<Card> kept) =>
      kept.fold(0, (s, c) => s + _counter.value(c));

  @override
  int chopNeed(int seat) => chopCounts[seat.clamp(0, chopCounts.length - 1)];
}
