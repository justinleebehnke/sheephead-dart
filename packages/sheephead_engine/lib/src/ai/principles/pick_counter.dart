import '../../card.dart';
import '../../game_config.dart';
import '../../trump_evaluator.interface.dart';
import 'pick_counter.interface.dart';

/// Trump count by strength (v19), as people count it: every trump [trump],
/// then the extras: the best trump [best], the next two [next], any other
/// queen [queen], a trump below the ten [low], a fail ace or ten
/// [failAceTen]. The partner card (J♦) is left out toward picking, where
/// holding it means playing alone and raises the number needed ([alone]
/// instead of [thresholds]); a stealer is alone anyway, so toward stealing
/// it is a jack. Seats go first in line, second, third, last. The numbers
/// were fitted to decisions played out both ways and won duels; see
/// `AI_PRINCIPLES.md`, also for the timid-table ones.
class PickCounter implements IPickCounter {
  const PickCounter(
    this._config,
    this._trump, {
    this.trump = 5,
    this.best = 4,
    this.next = 2,
    this.queen = 1,
    this.low = -1,
    this.failAceTen = 1,
    this.thresholds = const [20, 20, 14, 14],
    this.alone = const [23, 24, 23, 15],
    this.timidThresholds = const [20, 20, 20, 20],
    this.timidAlone = const [23, 24, 23, 21],
    this.stealThresholds = const [35, 34, 33],
  });

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final int trump;
  final int best;
  final int next;
  final int queen;
  final int low;
  final int failAceTen;
  final List<int> thresholds;
  final List<int> alone;
  final List<int> timidThresholds;
  final List<int> timidAlone;

  /// The counts to steal at, by the seat that picked (v20): the later the
  /// picker chose, the weaker the hand they may have picked with.
  final List<int> stealThresholds;

  @override
  int value(Card card) => card == _config.partnerCard ? 0 : stealValue(card);

  @override
  int stealValue(Card card) =>
      (_trump.isTrump(card) ? trump : 0) + _extra(card);

  int _extra(Card card) {
    final isAceOrTen = card.rank == Rank.ace || card.rank == Rank.ten;
    if (!_trump.isTrump(card)) return isAceOrTen ? failAceTen : 0;
    final rank = _config.trumpOrder.indexOf(card);
    if (rank == 0) return best;
    if (rank < 3) return next;
    if (card.rank == Rank.queen) return queen;
    return card.rank == Rank.jack || isAceOrTen ? 0 : low;
  }

  @override
  int need(int seat, List<Card> hand) =>
      (hand.contains(_config.partnerCard) ? alone : thresholds)[seat];

  @override
  int timidNeed(int seat, List<Card> hand) =>
      (hand.contains(_config.partnerCard) ? timidAlone : timidThresholds)[seat];

  @override
  int stealNeed(int pickerSeat) => stealThresholds[pickerSeat];

  @override
  String workings(List<Card> hand) {
    final counted = [
      for (final c in hand)
        if (c != _config.partnerCard) c,
    ];
    final trumps = counted.where(_trump.isTrump).length;
    return [
      '${trumps == 0 ? 'no' : trumps} ${trumps == 1 ? 'trump' : 'trumps'}'
          '${counted.length < hand.length ? ' besides the $_partner' : ''} '
          '${trumps * trump}',
      for (final c in counted)
        if (_extra(c) != 0) '${c.label} ${_signed(_extra(c))}',
    ].join(', ');
  }

  @override
  String scale() =>
      'The count: each trump $trump, leaving out the $_partner; $_extras '
      'Holding the $_partner you would play alone, so you need more: '
      '${alone.take(alone.length - 1).join(', ')} or ${alone.last} by seat.';

  @override
  String stealScale() =>
      'The count: each trump $trump, the $_partner too (a stealer is alone '
      'anyway); $_extras';

  String get _partner => _config.partnerCard.label;

  String get _extras {
    final order = _config.trumpOrder;
    final lowest = [
      for (final c in order)
        if (_extra(c) == low) c.label,
    ];
    return 'then the ${order[0].label} ${_signed(best)}, the '
        '${order[1].label} and ${order[2].label} ${_signed(next)}, any other '
        'queen ${_signed(queen)}, a fail ace or ten ${_signed(failAceTen)}, '
        'the ${lowest.take(lowest.length - 1).join(', ')} and ${lowest.last} '
        '${_signed(low)}.';
  }

  static String _signed(int n) => n < 0 ? '−${-n}' : '+$n';
}
