import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_names.interface.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// On lead with no better idea: lead the card that costs least.
class LeadCheapest implements IPlayPrinciple {
  const LeadCheapest(this._values, this._names);

  final ICardValues _values;
  final ICardNames _names;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.trick.isNotEmpty) return null;
    final card = _values.cheapest(read.legalCards);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead ${_names.name(card, read.legalCards)}',
      reasons: [
        'Nothing here is worth leading for its own sake, so lead your '
            'cheapest card, the ${card.label}, and keep your strength for later.',
        ?_names.sameNote(card, read.legalCards),
      ],
    );
  }
}
