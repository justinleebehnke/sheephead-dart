import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// A defender with nothing but trump: the boss if held, otherwise the
/// lowest.
class DefenderLeadsTrump implements IPlayPrinciple {
  const DefenderLeadsTrump(this._values);

  final ICardValues _values;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.defender || read.trick.isNotEmpty) return null;
    if (read.legalCards.any((c) => !_values.isTrump(c))) return null;
    final boss = read.bossTrump;
    final card = boss ?? _values.weakest(read.legalCards);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'You have no fail left, so you must lead trump.',
        if (boss != null)
          'Your ${boss.label} is the highest trump left: it wins for certain.'
        else
          'Lead your lowest, the ${card.label}, and keep your better trump '
              'for beating the picker later.',
      ],
    );
  }
}
