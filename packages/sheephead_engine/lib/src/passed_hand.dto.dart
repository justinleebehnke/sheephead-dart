import 'card.dart';
import 'player_id.dart';

/// A hand someone passed earlier this game: public, since they have played
/// all of it face up.
class PassedHandDto {
  const PassedHandDto({
    required this.playerId,
    required this.seat,
    required this.cards,
  });

  final PlayerId playerId;

  /// Their place in the pick order: 0 for the first to choose, 3 for the last.
  final int seat;

  /// In the order played.
  final List<Card> cards;
}
