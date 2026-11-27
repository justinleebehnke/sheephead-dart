import 'card.dart';
import 'player_id.dart';

sealed class CommandDto {
  const CommandDto();
}

final class PassCommandDto extends CommandDto {
  const PassCommandDto(this.playerId);
  final PlayerId playerId;
}

final class PickCommandDto extends CommandDto {
  const PickCommandDto(this.playerId);
  final PlayerId playerId;
}

final class BuryCommandDto extends CommandDto {
  const BuryCommandDto({
    required this.playerId,
    required this.cards,
    required this.chop,
  });
  final PlayerId playerId;
  final List<Card> cards;

  /// The going-alone announcement: an explicit chop, or the mandatory
  /// announcement that the partner card is being buried.
  final bool chop;
}

final class StealCommandDto extends CommandDto {
  const StealCommandDto(this.playerId);
  final PlayerId playerId;
}

final class DeclineStealCommandDto extends CommandDto {
  const DeclineStealCommandDto(this.playerId);
  final PlayerId playerId;
}

final class PlayCardCommandDto extends CommandDto {
  const PlayCardCommandDto({required this.playerId, required this.card});
  final PlayerId playerId;
  final Card card;
}
