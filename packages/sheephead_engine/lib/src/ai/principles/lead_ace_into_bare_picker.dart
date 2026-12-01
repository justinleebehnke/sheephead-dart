import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Counting trump: once the picker has shown out of trump, a defender on
/// lead can lead a fail ace; the picker can't trump it. (Under test.)
class LeadAceIntoBarePicker implements IPlayPrinciple {
  const LeadAceIntoBarePicker(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.defender || read.trick.isNotEmpty) return null;
    if (!read.isPickerOutOfTrump) return null;
    final aces = [
      for (final c in read.legalCards)
        if (!_values.isTrump(c) && c.rank == Rank.ace) c,
    ];
    if (aces.isEmpty) return null;
    final card = aces.first;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'The picker showed out of trump on a trump lead, so they have none '
            'left to trump your ace.',
        'Lead the ${card.label}: it is the highest card of its suit, and its '
            '11 points come to your side.',
      ],
    );
  }
}
