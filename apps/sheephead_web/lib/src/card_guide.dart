import 'package:sheephead_engine/sheephead_engine.dart';

/// Card facts for new players, under the house variant (Spitzer).
const _trump = TrumpEvaluator(TrumpOrders.spitzer);
final _deck = GameConfig.spitzer4().deckComposition.cards;

/// Fail cards in one fail suit, weakest first.
List<Card> _failSuit(Suit suit) => [
  for (final c in _deck)
    if (c.suit == suit && !_trump.isTrump(c)) c,
]..sort((a, b) => _trump.failRank(a) - _trump.failRank(b));

final int _failSuitSize = _failSuit(Suit.clubs).length;

bool isTrumpCard(Card card) => _trump.isTrump(card);

int cardPoints(Card card) => _trump.cardPoints(card);

/// A higher number beats a lower one: fail cards count up from 1 within
/// their suit, and every trump outranks every fail card, up to the Q♣.
int cardStrength(Card card) {
  final order = TrumpOrders.spitzer;
  return _trump.isTrump(card)
      ? _failSuitSize + order.length - order.indexOf(card)
      : _failSuit(card.suit).indexOf(card) + 1;
}

/// The highest trump nobody has played yet this hand, while cards are being
/// played; otherwise null.
Card? highestCardOut(PlayerViewDto view) {
  final phase = view.phase;
  if (phase is! TrickPlayPhaseViewDto) return null;
  final played = {
    for (final t in phase.history)
      for (final p in t.plays) p.card,
    for (final p in phase.trick) p.card,
  };
  return TrumpOrders.spitzer.where((c) => !played.contains(c)).firstOrNull;
}
