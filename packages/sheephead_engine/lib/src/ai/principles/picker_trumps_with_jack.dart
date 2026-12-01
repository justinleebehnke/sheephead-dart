import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Picker trumping a fail lead early: use a jack rather than a rich low
/// diamond (A♦, 10♦, K♦). The jack holds better against an overtrump, and
/// if it is beaten it gives away 2 points, not 10 or 11. (Found by the
/// trained network.)
class PickerTrumpsWithJack implements IPlayPrinciple {
  const PickerTrumpsWithJack(this._values, {this.minTrumpOut = 4});

  final ICardValues _values;

  /// Only while this many trump are still out against you.
  final int minTrumpOut;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.picker || read.trick.isEmpty) return null;
    if (_values.isTrump(read.trick.first.card)) return null;
    if (read.outstandingTrump.length < minTrumpOut) return null;
    final winners = read.winningCards.where(_values.isTrump).toList();
    if (winners.isEmpty) return null;
    final cheapest = _values.weakest(winners);
    final jacks = winners.where((c) => c.rank == Rank.jack).toList();
    if (jacks.isEmpty || _values.points(cheapest) <= 2) return null;
    final card = _values.weakest(jacks);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Trump in with the ${card.label}',
      reasons: [
        'You can\'t follow suit, so trump in.',
        'Use the ${card.label} rather than the ${cheapest.label}: with '
            '${read.outstandingTrump.length} trump still out, a jack is '
            'likelier to hold, and if it is beaten it gives away 2 points, '
            'not ${_values.points(cheapest)}.',
      ],
    );
  }
}
