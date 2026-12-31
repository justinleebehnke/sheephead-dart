import '../ai/principles/equal_cards.interface.dart';
import '../command.dto.dart';
import '../player_view.dto.dart';
import 'move_matcher.interface.dart';

class MoveMatcher implements IMoveMatcher {
  const MoveMatcher(this._equal);
  final IEqualCards _equal;

  @override
  bool isAsGood(CommandDto played, CommandDto choice, PlayerViewDto view) =>
      isSame(played, choice) ||
      switch ((played, choice)) {
        (
          PlayCardCommandDto(card: final x),
          PlayCardCommandDto(card: final y),
        ) =>
          _equal.equalTo(y, view).contains(x),
        _ => false,
      };

  @override
  bool isSame(CommandDto a, CommandDto b) => switch ((a, b)) {
    (PickCommandDto(), PickCommandDto()) ||
    (PassCommandDto(), PassCommandDto()) ||
    (StealCommandDto(), StealCommandDto()) ||
    (DeclineStealCommandDto(), DeclineStealCommandDto()) => true,
    (PlayCardCommandDto(card: final x), PlayCardCommandDto(card: final y)) =>
      x == y,
    (
      BuryCommandDto(cards: final x, chop: final xChop),
      BuryCommandDto(cards: final y, chop: final yChop),
    ) =>
      xChop == yChop && x.toSet().containsAll(y) && y.toSet().containsAll(x),
    _ => false,
  };
}
