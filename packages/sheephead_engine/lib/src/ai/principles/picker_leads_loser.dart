import '../../card.dart';
import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Picker on lead with trump mostly gone: lead a fail loser now, while the
/// defenders still hold low cards, rather than last, when each can schmear
/// a ten or an ace onto it. (From a tutor's lesson; under test.)
class PickerLeadsLoser implements IPlayPrinciple {
  const PickerLeadsLoser(this._values, {this.maxTrumpOut = 3});

  final ICardValues _values;

  /// Only once this few trump are still out against you.
  final int maxTrumpOut;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.picker || read.trick.isNotEmpty) return null;
    if (read.outstandingTrump.length > maxTrumpOut) return null;
    final losers = [
      for (final c in read.legalCards)
        if (!_values.isTrump(c) && c.rank != Rank.ace) c,
    ];
    if (losers.isEmpty) return null;
    final card = _values.cheapest(losers);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'Only ${read.outstandingTrump.length} trump are still out, so get '
            'rid of your loser now.',
        'Lead the ${card.label} while the defenders still hold low cards; '
            'saved for the last trick, it lets each of them schmear a ten or '
            'an ace onto it.',
      ],
    );
  }
}
