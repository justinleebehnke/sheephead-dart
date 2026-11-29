import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// The partner on lead: the boss trump if held, otherwise a low trump
/// through to the picker.
class PartnerLeadsTrump implements IPlayPrinciple {
  const PartnerLeadsTrump(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.partner || read.trick.isNotEmpty) return null;
    final boss = read.bossTrump;
    if (boss != null) {
      return AdviceDto(
        command: PlayCardCommandDto(playerId: read.playerId, card: boss),
        summary: 'Lead the ${boss.label}',
        reasons: [
          'Your ${boss.label} is the highest trump left, so it wins for '
              'certain.',
          'Leading trump helps the picker: it pulls the defenders\' trump '
              'and the picker can schmear on your sure winner.',
        ],
      );
    }
    final trump = read.legalCards.where(_values.isTrump).toList();
    final ok =
        trump.length >= 2 || (!read.isPartnerRevealed && trump.isNotEmpty);
    if (!ok) return null;
    final card = _values.weakest(trump);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'As the partner, lead trump to the picker: the picker holds the most '
            'trump and wants the defenders\' trump drawn out.',
        'Lead low, the ${card.label}: the picker can win it cheaply, and '
            '${read.isPartnerRevealed ? 'you keep your higher trump for later.' : 'it doesn\'t give away that you are the partner.'}',
      ],
    );
  }
}
