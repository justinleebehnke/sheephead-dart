import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Your side has the trick for sure: schmear your richest card.
class SafeSchmear implements IPlayPrinciple {
  const SafeSchmear(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || !read.friends.contains(winning.playerId)) {
      return null;
    }
    final isLast = read.playersAfter.isEmpty;
    final onlyFriendsBehind = read.playersAfter.every(read.friends.contains);
    if (!isLast && !read.isWinnerUnbeatable && !onlyFriendsBehind) return null;
    final card = _values.richest(read.legalCards);
    final why = isLast
        ? 'You play last and a friend\'s ${winning.card.label} is winning: the trick is yours.'
        : read.isWinnerUnbeatable
        ? 'A friend\'s ${winning.card.label} is winning and no card still out can beat it.'
        : 'A friend\'s ${winning.card.label} is winning and only friends play after you.';
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Schmear the ${card.label}',
      reasons: [
        why,
        if (_values.points(card) > 0)
          'Get points home when you are sure: the ${card.label} adds '
              '${_values.points(card)} points to your side.'
        else
          'You have no points to add, so play your least useful card.',
        if (read.role == PlayRole.defender && !read.isPartnerRevealed)
          'Unsure who is who? The picker is your enemy, and whoever beats '
              'the picker is your friend.',
      ],
    );
  }
}
