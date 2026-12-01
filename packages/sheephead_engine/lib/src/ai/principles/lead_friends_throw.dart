import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Defender on lead: lead the suit a friend threw off. The friend is short
/// in it and may trump; your points go to your side. (From a tutor's
/// lesson; under test.)
class LeadFriendsThrow implements IPlayPrinciple {
  const LeadFriendsThrow(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.defender || read.trick.isNotEmpty) return null;
    for (final suit in read.friendThrowSuits) {
      final inSuit = [
        for (final c in read.legalCards)
          if (!_values.isTrump(c) && c.suit == suit) c,
      ];
      if (inSuit.isEmpty) continue;
      final card = _values.richest(inSuit);
      return AdviceDto(
        command: PlayCardCommandDto(playerId: read.playerId, card: card),
        summary: 'Lead the ${card.label}',
        reasons: [
          'A friend threw off a ${suit.name.substring(0, suit.name.length - 1)} '
              'earlier, so they are short in ${suit.name} and may trump it.',
          'Lead the ${card.label}: if your friend takes it, its points are '
              'yours.',
        ],
      );
    }
    return null;
  }
}
