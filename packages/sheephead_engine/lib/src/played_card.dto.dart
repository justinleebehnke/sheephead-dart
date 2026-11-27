import 'card.dart';
import 'player_id.dart';

/// One card on the table and who played it.
class PlayedCardDto {
  const PlayedCardDto({required this.playerId, required this.card});
  final PlayerId playerId;
  final Card card;
}
