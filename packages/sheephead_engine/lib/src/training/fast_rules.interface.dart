import '../card.dart';

/// Rules a beginner can use at a glance: count trumps, nothing to add up.
/// Seats are 0 (first to choose) to 3 (the dealer). The AI's own count
/// (`IPickCounter`) picks a few more hands; these never say yes lightly.
abstract interface class IFastRules {
  /// The trumps [seat] needs to pick with [hand], which matters only for
  /// whether it holds the partner card (picking with it is playing alone).
  int trumpsNeeded(int seat, List<Card> hand);

  /// The trumps in [hand] toward picking: the partner card is left out.
  int trumpsToPick(List<Card> hand);

  bool isPick(int seat, List<Card> hand);

  /// Whether [hand] is strong enough to go alone, by a chop (the six cards
  /// kept after the bury) or a steal (the six dealt).
  bool isAlone(List<Card> hand);
}
