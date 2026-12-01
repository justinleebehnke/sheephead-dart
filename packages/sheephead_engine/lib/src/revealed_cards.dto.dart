import 'card.dart';
import 'player_id.dart';

/// One player's hand, shown face up.
class RevealedHandDto {
  const RevealedHandDto({required this.playerId, required this.cards});
  final PlayerId playerId;
  final List<Card> cards;
}

/// Everything at the table, face up: only for someone who is not playing
/// (a spectator), never for a player.
class RevealedCardsDto {
  const RevealedCardsDto({
    required this.hands,
    required this.blind,
    required this.buried,
    this.actingId,
  });

  /// Every player's hand, by seat.
  final List<RevealedHandDto> hands;

  /// The blind, while nobody has picked it up.
  final List<Card> blind;
  final List<Card> buried;

  /// Whose turn it is; null while nobody has to act.
  final PlayerId? actingId;
}
