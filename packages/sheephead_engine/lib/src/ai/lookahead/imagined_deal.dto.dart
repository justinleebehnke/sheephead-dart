import '../../card.dart';

/// One way the cards a player cannot see might lie.
class ImaginedDealDto {
  const ImaginedDealDto({required this.hands, required this.bury});

  /// By seat, the player's own real hand first.
  final List<List<Card>> hands;
  final List<Card> bury;
}
