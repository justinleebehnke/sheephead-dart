import 'played_card.dto.dart';
import 'player_id.dart';

/// A finished trick: public information once the cards have been played.
class TakenTrickDto {
  const TakenTrickDto({
    required this.plays,
    required this.winnerId,
    required this.points,
  });

  /// In the order played; the first entry led the trick.
  final List<PlayedCardDto> plays;
  final PlayerId winnerId;
  final int points;
}
