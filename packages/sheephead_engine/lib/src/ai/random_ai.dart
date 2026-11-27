import 'dart:math';

import '../card.dart';
import '../command.dto.dart';
import '../phase_view.dto.dart';
import '../player_view.dto.dart';
import 'sheephead_ai.interface.dart';

/// The control baseline: a coin flip for every yes/no decision and a uniform
/// choice among the legal options otherwise.
class RandomAi implements ISheepheadAi {
  const RandomAi(this._random);

  final Random _random;

  @override
  CommandDto decidePick(PlayerViewDto view) {
    return _random.nextBool()
        ? PickCommandDto(view.id)
        : PassCommandDto(view.id);
  }

  @override
  CommandDto decideBury(PlayerViewDto view) {
    final phase = view.phase as BuryPhaseViewDto;
    final shuffled = List<Card>.of(view.hand)..shuffle(_random);
    final cards = shuffled.take(2).toList();
    final isAnnouncementRequired = cards.any(phase.announcedBuryCards.contains);
    return BuryCommandDto(
      playerId: view.id,
      cards: cards,
      chop:
          isAnnouncementRequired || (phase.isChopAllowed && _random.nextBool()),
    );
  }

  @override
  CommandDto declareSteal(PlayerViewDto view) {
    return _random.nextBool()
        ? StealCommandDto(view.id)
        : DeclineStealCommandDto(view.id);
  }

  @override
  CommandDto decidePlay(PlayerViewDto view) {
    final legal = (view.phase as TrickPlayPhaseViewDto).legalCards;
    return PlayCardCommandDto(
      playerId: view.id,
      card: legal[_random.nextInt(legal.length)],
    );
  }
}
