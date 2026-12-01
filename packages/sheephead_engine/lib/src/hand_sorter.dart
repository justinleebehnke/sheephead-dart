import 'card.dart';
import 'hand_sorter.interface.dart';
import 'trump_evaluator.interface.dart';

/// Trump first, highest on the left; then the fail suits in club, spade,
/// heart (then diamond) order, each highest first.
class HandSorter implements IHandSorter {
  const HandSorter(this._trump);

  final ITrumpEvaluator _trump;

  static const _failSuits = [
    Suit.clubs,
    Suit.spades,
    Suit.hearts,
    Suit.diamonds,
  ];

  /// Fail cards from highest to lowest.
  static const _failRanks = [
    Rank.ace,
    Rank.ten,
    Rank.king,
    Rank.queen,
    Rank.jack,
    Rank.nine,
    Rank.eight,
    Rank.seven,
  ];

  @override
  List<Card> sort(List<Card> hand) => [...hand]..sort(_compare);

  int _compare(Card a, Card b) {
    final ta = _trump.trumpRank(a);
    final tb = _trump.trumpRank(b);
    if (ta != null && tb != null) return tb.compareTo(ta);
    if (ta != null) return -1;
    if (tb != null) return 1;
    final suit = _failSuits
        .indexOf(a.suit)
        .compareTo(_failSuits.indexOf(b.suit));
    if (suit != 0) return suit;
    return _failRanks.indexOf(a.rank).compareTo(_failRanks.indexOf(b.rank));
  }
}
