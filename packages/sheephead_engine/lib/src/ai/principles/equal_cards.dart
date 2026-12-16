import '../../card.dart';
import '../../phase_view.dto.dart';
import '../../player_view.dto.dart';
import 'card_values.interface.dart';
import 'equal_cards.interface.dart';

/// Two trump are equal when no unseen card ranks between them (the cards
/// between are in hand, buried by this player or already played) and they
/// are worth the same points. Points may differ when the cards are sure to
/// win the trick, since the points come back either way. The partner card
/// is never equal: playing it tells the table who the partner is. Fail
/// cards are left to `ICardNames`.
class EqualCards implements IEqualCards {
  const EqualCards(this._values, this._partnerCard);

  final ICardValues _values;
  final Card _partnerCard;

  @override
  List<Card> equalTo(Card card, PlayerViewDto view) {
    final phase = view.phase;
    final rank = _values.trumpRank(card);
    if (rank == null || card == _partnerCard) return [card];
    if (phase is! TrickPlayPhaseViewDto) return [card];
    final seen = {
      ...view.hand,
      ...view.myBury,
      for (final t in phase.history) ...[for (final p in t.plays) p.card],
      for (final p in phase.trick) p.card,
    };
    final ranksSeen = {for (final c in seen) ?_values.trumpRank(c)};
    bool isGap(int a, int b) => [
      for (var x = (a < b ? a : b) + 1; x < (a < b ? b : a); x++) x,
    ].any((x) => !ranksSeen.contains(x));
    final isSure = _isSureWinner(rank, ranksSeen, phase);
    final equal = [
      for (final c in phase.legalCards)
        if (c != card && c != _partnerCard)
          if (_values.trumpRank(c) case final r?)
            if (!isGap(rank, r) &&
                (isSure || _values.points(c) == _values.points(card)))
              c,
    ]..sort((a, b) => _values.trumpRank(b)!.compareTo(_values.trumpRank(a)!));
    return [card, ...equal];
  }

  /// No unseen trump ranks above [rank], and nothing in the trick beats it.
  bool _isSureWinner(
    int rank,
    Set<int> ranksSeen,
    TrickPlayPhaseViewDto phase,
  ) {
    final top = [
      for (final s in Suit.values)
        for (final r in Rank.values) _values.trumpRank(Card(s, r)) ?? -1,
    ].reduce((a, b) => a > b ? a : b);
    for (var x = rank + 1; x <= top; x++) {
      if (!ranksSeen.contains(x)) return false;
    }
    return phase.trick.every((p) => (_values.trumpRank(p.card) ?? -1) < rank);
  }
}
