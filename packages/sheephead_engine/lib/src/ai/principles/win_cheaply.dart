import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// An enemy is winning and you can beat it: win as cheaply as you can.
class WinCheaply implements IPlayPrinciple {
  const WinCheaply(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (winning == null || read.winningCards.isEmpty) return null;
    final card = _values.weakest(read.winningCards);
    final isTrumpIn =
        _values.isTrump(card) && !_values.isTrump(read.trick.first.card);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: '${isTrumpIn ? 'Trump in' : 'Take it'} with the ${card.label}',
      reasons: [
        'The ${winning.card.label} is winning for the other side, with '
            '${read.trickPoints} points on the table.',
        if (read.playersAfter.any(read.friends.contains))
          'The ${card.label} is the cheapest card that beats it. Win as '
              'cheaply as you can: a friend behind you may still help, and '
              'your high trump is worth more later.'
        else if (read.playersAfter.isEmpty)
          'You play last, so the ${card.label}, the cheapest card that beats '
              'it, takes the trick for sure.'
        else
          'The ${card.label} is the cheapest card that beats it; your high '
              'trump is worth more later. Players still to come could beat '
              'it, so it may not hold.',
      ],
    );
  }
}
