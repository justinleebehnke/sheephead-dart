import '../../card.dart';
import '../../player_view.dto.dart';

/// Which legal cards would do exactly what [card] does, from what the
/// player has seen: a hint names them all rather than pretend one is best.
abstract interface class IEqualCards {
  /// [card] first, then the cards equal to it, highest first.
  List<Card> equalTo(Card card, PlayerViewDto view);
}
