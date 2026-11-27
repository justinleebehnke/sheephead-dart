import '../card.dart';
import '../game_config.dart';
import 'hand_evaluator.interface.dart';

/// Counts power: 3 for each of the five top trump, 2 for the next four,
/// 1 for any other trump and for a fail ace.
class HandEvaluator implements IHandEvaluator {
  const HandEvaluator(this._config);

  final GameConfig _config;

  @override
  int strength(List<Card> hand) {
    var total = 0;
    for (final card in hand) {
      total += cardStrength(card);
    }
    return total;
  }

  @override
  int cardStrength(Card card) {
    final place = _config.trumpOrder.indexOf(card);
    if (place < 0) return card.rank == Rank.ace ? 1 : 0;
    if (place < 5) return 3;
    if (place < 9) return 2;
    return 1;
  }
}
