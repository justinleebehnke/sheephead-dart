import '../../command.dto.dart';
import '../advice.dto.dart';
import 'play_principle.interface.dart';
import 'table_read.dto.dart';

/// One legal card: no decision to explain.
class OnlyCard implements IPlayPrinciple {
  const OnlyCard();

  @override
  AdviceDto? advise(TableReadDto read) {
    if (read.legalCards.length != 1) return null;
    final card = read.legalCards.single;
    final lead = read.trick.firstOrNull?.card;
    return AdviceDto(
      command: PlayCardCommandDto(playerId: read.playerId, card: card),
      summary: 'Play the ${card.label}',
      reasons: [
        lead == null
            ? 'It is your last card.'
            : 'You must follow the ${lead.label} if you can, and the '
                  '${card.label} is the only card you have that may be played.',
      ],
    );
  }
}
