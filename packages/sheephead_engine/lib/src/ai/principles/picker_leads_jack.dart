import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Picker on lead while the boss trump is still out: lead a jack (or, with
/// none, your lowest trump), not your queens. A queen led now runs into the
/// Q♣ or 7♦; kept, it wins once those have fallen. (Found by the trained
/// network.)
class PickerLeadsJack implements IPlayPrinciple {
  const PickerLeadsJack(this._values, {this.isLowestTrumpLed = false});

  final ICardValues _values;

  /// Lead the lowest trump instead of the lowest jack (under test).
  final bool isLowestTrumpLed;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.picker || read.trick.isNotEmpty) return null;
    if (read.bossTrump != null) return null;
    final trump = read.legalCards.where(_values.isTrump).toList();
    if (trump.length < 2) return null;
    final jacks = trump.where((c) => c.rank == Rank.jack).toList();
    final card = _values.weakest(
      jacks.isEmpty || isLowestTrumpLed ? trump : jacks,
    );
    final best = _values.strongest(trump);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'As picker, lead trump to pull the defenders\' trump.',
        'A higher trump than your ${best.label} is still out, so leading it '
            'now could just feed it to them. Lead the ${card.label} instead '
            'and keep the ${best.label} to win a trick once the top trump '
            'have fallen.',
      ],
    );
  }
}
