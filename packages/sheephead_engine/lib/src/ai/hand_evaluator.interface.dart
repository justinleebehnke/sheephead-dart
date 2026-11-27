import '../card.dart';

abstract interface class IHandEvaluator {
  /// A rough measure of how many tricks [hand] can control. Higher is
  /// stronger.
  int strength(List<Card> hand);

  /// The contribution of a single card to [strength].
  int cardStrength(Card card);
}
