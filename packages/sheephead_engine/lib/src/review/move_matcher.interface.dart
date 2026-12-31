import '../command.dto.dart';
import '../player_view.dto.dart';

abstract interface class IMoveMatcher {
  /// Whether two moves are one and the same.
  bool isSame(CommandDto a, CommandDto b);

  /// Whether [played] does what [choice] does for a player seeing [view]:
  /// the same move, or a card exactly equal to it.
  bool isAsGood(CommandDto played, CommandDto choice, PlayerViewDto view);
}
