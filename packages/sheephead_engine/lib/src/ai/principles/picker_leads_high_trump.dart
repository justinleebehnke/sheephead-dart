import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Picker on lead with trump to spare: lead your highest trump to pull the
/// defenders' trump.
class PickerLeadsHighTrump implements IPlayPrinciple {
  const PickerLeadsHighTrump(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.picker || read.trick.isNotEmpty) return null;
    final trump = read.legalCards.where(_values.isTrump).toList();
    final hasBoss = read.bossTrump != null;
    if (trump.length < 2 && !(trump.length == 1 && hasBoss)) return null;
    final card = _values.strongest(trump);
    final out = read.outstandingTrump.length;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'As picker, lead trump: you hold more of it than anyone, and every '
            'trump round strips the defenders of the cards they would use '
            'to beat your points.',
        'Lead your highest, the ${card.label}: a high trump forces out the '
            'high trump against you, or wins the trick outright. $out trump '
            '${out == 1 ? 'is' : 'are'} still out.',
      ],
    );
  }
}
