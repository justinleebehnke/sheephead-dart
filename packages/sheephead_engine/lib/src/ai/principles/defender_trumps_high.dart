import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Defender trumping a fail lead with an enemy still to play: use a jack
/// rather than a low diamond, which the picker or partner can overtrump
/// cheaply. (From a tutor's lesson; under test.)
class DefenderTrumpsHigh implements IPlayPrinciple {
  const DefenderTrumpsHigh(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    final winning = read.winning;
    if (read.role != PlayRole.defender || winning == null) return null;
    if (_values.isTrump(read.trick.first.card)) return null;
    if (read.friends.contains(winning.playerId)) return null;
    if (!read.playersAfter.any((p) => !read.friends.contains(p))) return null;
    final winners = read.winningCards.where(_values.isTrump).toList();
    if (winners.isEmpty) return null;
    final cheapest = _values.weakest(winners);
    if (cheapest.rank == Rank.jack || cheapest.rank == Rank.queen) {
      return null;
    }
    final jacks = winners.where((c) => c.rank == Rank.jack).toList();
    if (jacks.isEmpty) return null;
    final card = _values.weakest(jacks);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Trump in with the ${card.label}',
      reasons: [
        'The ${winning.card.label} is winning for the other side, and an '
            'enemy still plays after you.',
        'Trump high enough to hold: the ${card.label} rather than the '
            '${cheapest.label}, which they could overtrump cheaply.',
      ],
    );
  }
}
