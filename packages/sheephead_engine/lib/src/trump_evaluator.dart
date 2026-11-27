import 'card.dart';
import 'trump_evaluator.interface.dart';

/// Evaluates cards against a trump order given as data (strongest first), so
/// a new variant is a new list rather than a new class.
class TrumpEvaluator implements ITrumpEvaluator {
  const TrumpEvaluator(this._trumpOrder);

  final List<Card> _trumpOrder;

  @override
  bool isTrump(Card card) => _trumpOrder.contains(card);

  @override
  int? trumpRank(Card card) {
    final index = _trumpOrder.indexOf(card);
    return index < 0 ? null : _trumpOrder.length - 1 - index;
  }

  @override
  int failRank(Card card) => switch (card.rank) {
    Rank.ace => 5,
    Rank.ten => 4,
    Rank.king => 3,
    Rank.nine => 2,
    Rank.eight => 1,
    _ => 0,
  };

  @override
  int cardPoints(Card card) => switch (card.rank) {
    Rank.ace => 11,
    Rank.ten => 10,
    Rank.king => 4,
    Rank.queen => 3,
    Rank.jack => 2,
    _ => 0,
  };
}
