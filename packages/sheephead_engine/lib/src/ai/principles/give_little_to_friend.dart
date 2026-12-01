import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_names.interface.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A friend is winning but it isn't safe: give little.
class GiveLittleToFriend implements IPlayPrinciple {
  const GiveLittleToFriend(this._values, this._names);

  final ICardValues _values;
  final ICardNames _names;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || !read.friends.contains(winning.playerId)) {
      return null;
    }
    final choice = _names.prefer(
      _values.cheapest(read.legalCards),
      read.legalCards,
      read.hand,
    );
    final card = choice.card;
    final why = choice.why;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: why == null
          ? 'Play ${_names.name(card, read.legalCards)}'
          : 'Play the ${card.label}',
      reasons: [
        'A friend\'s ${winning.card.label} is winning, but an enemy still '
            'plays after you and might beat it.',
        'Don\'t risk points on it, and don\'t waste a winner on your own '
            'friend: play your cheapest card, the ${card.label}.',
        ?(why ?? _names.sameNote(card, read.legalCards)),
      ],
    );
  }
}
