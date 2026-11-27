import 'card.dart';
import 'trick_play.dart';
import 'trick_resolver.interface.dart';
import 'trump_evaluator.interface.dart';

class TrickResolver implements ITrickResolver {
  const TrickResolver(this._trump);

  final ITrumpEvaluator _trump;

  @override
  int winner(List<TrickPlay> trick) {
    final lead = trick.first.card;
    var best = trick.first;
    for (final play in trick.skip(1)) {
      if (beats(play.card, best.card, lead)) best = play;
    }
    return best.playerIndex;
  }

  @override
  bool beats(Card challenger, Card defender, Card lead) {
    final challengerRank = _trump.trumpRank(challenger);
    final defenderRank = _trump.trumpRank(defender);

    if (challengerRank != null && defenderRank != null) {
      return challengerRank > defenderRank;
    }
    if (challengerRank != null) return true;
    if (defenderRank != null) return false;

    if (_trump.isTrump(lead)) return false;
    if (challenger.suit != lead.suit) return false;
    if (defender.suit != lead.suit) return true;
    return _trump.failRank(challenger) > _trump.failRank(defender);
  }
}
