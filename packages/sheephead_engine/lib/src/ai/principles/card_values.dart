import '../../card.dart';
import '../../trick_resolver.interface.dart';
import '../../trump_evaluator.interface.dart';
import 'card_values.interface.dart';

class CardValues implements ICardValues {
  const CardValues(this._trump, this._resolver);

  final ITrumpEvaluator _trump;
  final ITrickResolver _resolver;

  @override
  bool isTrump(Card card) => _trump.isTrump(card);

  @override
  int points(Card card) => _trump.cardPoints(card);

  @override
  int power(Card card) {
    final rank = _trump.trumpRank(card);
    return rank == null ? _trump.failRank(card) : 100 + rank;
  }

  @override
  int cheapness(Card card) => points(card) * 10 + power(card);

  @override
  int? trumpRank(Card card) => _trump.trumpRank(card);

  @override
  bool beats(Card challenger, Card defender, Card lead) =>
      _resolver.beats(challenger, defender, lead);

  @override
  Card cheapest(List<Card> cards) => _least(cards, cheapness);

  @override
  Card weakest(List<Card> cards) => _least(cards, power);

  @override
  Card strongest(List<Card> cards) => _least(cards, (c) => -power(c));

  @override
  Card richest(List<Card> cards) =>
      _least(cards, (c) => power(c) - points(c) * 200);

  Card _least(List<Card> cards, int Function(Card) key) =>
      cards.reduce((a, b) => key(b) < key(a) ? b : a);
}
