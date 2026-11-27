import 'card.dart';

/// What a card is worth and how strong it is under the configured variant.
abstract interface class ITrumpEvaluator {
  bool isTrump(Card card);

  /// Higher is stronger. Null for a card that is not trump.
  int? trumpRank(Card card);

  /// Higher is stronger within a fail suit.
  int failRank(Card card);

  int cardPoints(Card card);
}
