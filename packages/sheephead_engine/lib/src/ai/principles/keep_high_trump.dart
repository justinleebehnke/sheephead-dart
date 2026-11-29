import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Following a trump lead you can't win: play your lowest trump and keep
/// the high ones.
class KeepHighTrump implements IPlayPrinciple {
  const KeepHighTrump(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.trick.isEmpty || !_values.isTrump(read.trick.first.card)) {
      return null;
    }
    if (!read.legalCards.every(_values.isTrump)) return null;
    final card = _values.weakest(read.legalCards);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Play the ${card.label}',
      reasons: [
        'You must follow trump and you can\'t win this trick.',
        'Play your lowest trump, the ${card.label}, even if another is worth '
            'fewer points: a high trump will win a later trick, and the lead '
            'with it.',
      ],
    );
  }
}
