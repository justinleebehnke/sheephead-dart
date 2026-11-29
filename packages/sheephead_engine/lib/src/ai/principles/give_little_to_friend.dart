import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A friend is winning but it isn't safe: give little.
class GiveLittleToFriend implements IPlayPrinciple {
  const GiveLittleToFriend(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || !read.friends.contains(winning.playerId)) {
      return null;
    }
    final card = _values.cheapest(read.legalCards);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Play the ${card.label}',
      reasons: [
        'A friend\'s ${winning.card.label} is winning, but an enemy still '
            'plays after you and might beat it.',
        'Don\'t risk points on it, and don\'t waste a winner on your own '
            'friend: play your cheapest card, the ${card.label}.',
      ],
    );
  }
}
