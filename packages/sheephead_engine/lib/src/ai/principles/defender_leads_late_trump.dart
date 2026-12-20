import '../../command.dto.dart';
import '../advice.dto.dart';
import 'card_values.interface.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// Defender on lead once few trump are left out: lead trump (the boss if you
/// hold it, otherwise your lowest) to pull the picker's last trump before
/// your aces are trumped. (Found by the trained network; under test.)
class DefenderLeadsLateTrump implements IPlayPrinciple {
  const DefenderLeadsLateTrump(this._values, {this.maxTrumpOut = 4});

  final ICardValues _values;

  /// Only once this few trump are still out.
  final int maxTrumpOut;

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.role != PlayRole.defender || read.trick.isNotEmpty) return null;
    final out = read.outstandingTrump.length;
    if (out > maxTrumpOut) return null;
    final trump = read.legalCards.where(_values.isTrump).toList();
    if (trump.isEmpty) return null;
    final boss = read.bossTrump;
    final card = boss ?? _values.weakest(trump);
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Lead the ${card.label}',
      reasons: [
        'Only $out trump ${out == 1 ? 'is' : 'are'} still out, and the '
            'picker may hold them: a good fail card led now could just be '
            'trumped.',
        if (boss != null)
          'Your ${boss.label} is the highest trump left: it wins for certain.'
        else
          'Lead your lowest, the ${card.label}: if the picker takes it, it '
              'gives away no points, it makes the picker spend a trump, and '
              'you keep your better trump.',
      ],
    );
  }
}
