import '../../card.dart';

/// Where a seat comes in the pick order: 0 is first (left of the dealer),
/// the last is the dealer.
abstract interface class ISeatRule {
  /// Whether a player at [position] would pick [hand] knowing nothing about
  /// the blind — the guide's own rule, used to read what a pass means.
  bool wouldPick(List<Card> hand, int position);
}
