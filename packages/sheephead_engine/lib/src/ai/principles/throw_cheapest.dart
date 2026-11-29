import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// You can't win the trick: throw your cheapest card.
class ThrowCheapest implements IPlayPrinciple {
  const ThrowCheapest(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.trick.isEmpty) return null;
    final card = _values.cheapest(read.legalCards);
    final winning = read.winning!;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Throw the ${card.label}',
      reasons: [
        'You can\'t beat the ${winning.card.label}, so the trick goes to the '
            'other side.',
        if (_values.points(card) == 0)
          'Give them nothing: the ${card.label} carries no points.'
        else
          'Every card you can play carries points; the ${card.label} gives '
              'away the fewest (${_values.points(card)}) and keeps your more '
              'useful cards.',
      ],
    );
  }
}
