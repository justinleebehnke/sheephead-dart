import '../../card.dart';
import '../../game_config.dart';
import '../../trump_evaluator.interface.dart';
import '../principles/pick_counter.interface.dart';
import 'bury_judge.interface.dart';

/// Buries the way the strategy guide does: keep as much trump as possible,
/// leave the fail cards in as few suits as possible, and bank the most
/// valuable, lowest-ranking cards. Chops when the six cards kept reach
/// [chopCounts] on the pick count (v11), by the seat the picker chose in.
class BuryJudge implements IBuryJudge {
  const BuryJudge(
    this._config,
    this._trump,
    this._counter, {
    this.chopCounts = const [32, 33, 32, 32],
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
        score -= 100 + (_trump.trumpRank(card) ?? 0);
      } else {
        score += _trump.cardPoints(card);
        // An ace wins tricks of its own; a low card never will.
        if (card.rank == Rank.ace) score -= aceKeepWorth;
      }
    }
    final suits = {
      for (final c in kept)
        if (!_trump.isTrump(c)) c.suit,
    };
    return score - 15 * suits.length;
  }

  @override
  int chopCount(List<Card> kept) =>
      kept.fold(0, (s, c) => s + _counter.value(c, 0));

  @override
  int chopNeed(int seat) => chopCounts[seat.clamp(0, chopCounts.length - 1)];
}
