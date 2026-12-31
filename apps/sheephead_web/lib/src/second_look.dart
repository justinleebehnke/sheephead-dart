import 'package:sheephead_engine/sheephead_engine.dart';

import 'second_look.interface.dart';

class SecondLook implements ISecondLook {
  const SecondLook(this._advisor, this._equals);

  final IAdvisor _advisor;
  final IEqualCards _equals;

  @override
  bool strays(CommandDto move, PlayerViewDto view) {
    final hinted = _advisor.advise(view)?.command;
    return switch ((move, hinted)) {
      (_, null) => false,
      (PlayCardCommandDto(:final card), PlayCardCommandDto(card: final best)) =>
        !_equals.equalTo(best, view).contains(card),
      (
        BuryCommandDto(:final cards, :final chop),
        BuryCommandDto(cards: final best, chop: final bestChop),
      ) =>
        chop != bestChop || !cards.toSet().containsAll(best),
      (PickCommandDto(), PickCommandDto()) ||
      (PassCommandDto(), PassCommandDto()) ||
      (StealCommandDto(), StealCommandDto()) ||
      (DeclineStealCommandDto(), DeclineStealCommandDto()) => false,
      _ => true,
    };
  }
}
