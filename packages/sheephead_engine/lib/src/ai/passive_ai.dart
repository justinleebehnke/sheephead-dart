import '../command.dto.dart';
import '../phase_view.dto.dart';
import '../player_view.dto.dart';
import 'sheephead_ai.interface.dart';

/// Never picks, never steals, and plays the first card it legally can. Fully
/// predictable, which is what a scripted table needs.
class PassiveAi implements ISheepheadAi {
  const PassiveAi();

  @override
  CommandDto decidePick(PlayerViewDto view) => PassCommandDto(view.id);

  @override
  CommandDto decideBury(PlayerViewDto view) {
    final announced = (view.phase as BuryPhaseViewDto).announcedBuryCards;
    return BuryCommandDto(
      playerId: view.id,
      cards: [
        for (final card in view.hand)
          if (!announced.contains(card)) card,
      ].take(2).toList(),
      chop: false,
    );
  }

  @override
  CommandDto declareSteal(PlayerViewDto view) =>
      DeclineStealCommandDto(view.id);

  @override
  CommandDto decidePlay(PlayerViewDto view) {
    final legal = (view.phase as TrickPlayPhaseViewDto).legalCards;
    return PlayCardCommandDto(playerId: view.id, card: legal.first);
  }
}
