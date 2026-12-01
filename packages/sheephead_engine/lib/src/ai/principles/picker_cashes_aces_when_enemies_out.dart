import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Counting trump: once every enemy has shown out of trump, the picker
/// stops leading trump (nobody has any to pull) and cashes a fail ace.
/// (Under test.)
class PickerCashesAcesWhenEnemiesOut implements IPlayPrinciple {
  const PickerCashesAcesWhenEnemiesOut(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.picker || read.trick.isNotEmpty) return null;
    if (!read.areEnemiesOutOfTrump) return null;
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
        'Every defender has shown out of trump, so leading trump pulls '
            'nothing from them.',
        'Cash the ${card.label} instead: nobody can trump it, and your trump '
            'still win the tricks after.',
      ],
    );
  }
}
