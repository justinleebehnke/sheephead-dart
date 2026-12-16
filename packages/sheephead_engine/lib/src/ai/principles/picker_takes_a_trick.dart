import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A picker who has taken no trick yet, playing last to a trick they can
/// win, takes it, as cheaply as they can, even from a friend: a picker
/// who takes no trick pays every other player. (From the v11 review
/// triage; duels +0.11 and +0.10 a game, 2026-12-07.)
class PickerTakesATrick implements IPlayPrinciple {
  const PickerTakesATrick(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.picker || read.isTrickTaken) return null;
    if (read.trick.isEmpty || read.playersAfter.isNotEmpty) return null;
    if (read.winningCards.isEmpty) return null;
    final card = _values.weakest(read.winningCards);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Take it with the ${card.label}',
      reasons: [
        'As picker you have taken no trick yet, and a picker who takes no '
            'trick pays every other player.',
        'You play last, so the ${card.label}, the cheapest card that wins, '
            'takes this one for sure, even from a friend.',
      ],
    );
  }
}
