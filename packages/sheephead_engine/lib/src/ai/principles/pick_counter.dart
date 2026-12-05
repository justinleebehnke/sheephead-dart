import '../../card.dart';
import '../../game_config.dart';
import '../../trump_evaluator.interface.dart';
import 'pick_counter.interface.dart';

/// Every trump counts [trump], the best trump [bestBonus] more and the next
/// two [nextBonus] more; the partner card (J♦) [partnerCard] by seat, as
/// picking with it means playing alone; a fail ace or ten [failAceTen]; any
/// other card 0. Pick at the seat's number in [thresholds] (first in line,
/// second, third, last). The numbers were fitted to 3.9 million pick
/// decisions played out both ways; see `AI_PRINCIPLES.md`.
class PickCounter implements IPickCounter {
  const PickCounter(
    this._config,
    this._trump, {
    this.trump = 5,
    this.bestBonus = 4,
    this.nextBonus = 2,
    this.failAceTen = 1,
    this.partnerCard = const [-1, -3, -5, -1],
    this.thresholds = const [21, 21, 16, 14],
    this.stealThreshold = 33,
  });

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final int trump;
  final int bestBonus;
  final int nextBonus;
  final int failAceTen;
  final List<int> partnerCard;
  final List<int> thresholds;

  /// The count to steal at (v11), fitted to steal offers played out both
  /// ways; see `AI_PRINCIPLES.md`.
  final int stealThreshold;

  @override
  int value(Card card, int seat) {
    if (card == _config.partnerCard) return partnerCard[seat];
    final order = _config.trumpOrder;
    if (_trump.isTrump(card)) {
      final rank = order.indexOf(card);
      return trump + (rank == 0 ? bestBonus : (rank < 3 ? nextBonus : 0));
    }
    return card.rank == Rank.ace || card.rank == Rank.ten ? failAceTen : 0;
  }

  @override
  int need(int seat) => thresholds[seat];

  @override
  int stealNeed() => stealThreshold;

  @override
  String scale() {
    final order = _config.trumpOrder;
    final j = _config.partnerCard.label;
    return 'The count: every trump $trump, the ${order[0].label} '
        '${trump + bestBonus}, the ${order[1].label} and ${order[2].label} '
        '${trump + nextBonus}; the $j ${_signed(partnerCard[0])} '
        '(${_signed(partnerCard[1])} in second seat, '
        '${_signed(partnerCard[2])} in third), since with it you play '
        'alone; a fail ace or ten $failAceTen; anything else 0.';
  }

  static String _signed(int n) => n < 0 ? '−${-n}' : '$n';
}
