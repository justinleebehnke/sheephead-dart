import '../card.dart';
import '../game_config.dart';
import '../trump_evaluator.interface.dart';
import 'fast_rules.interface.dart';

/// Pick with four trumps first or second, three third or as the dealer;
/// holding the partner card, five others, or three as the dealer. Go alone
/// with nothing but trump and the best one. Checked against the AI's count
/// on every hand and seat (`AI_PRINCIPLES.md`, "Fast rules").
class FastRules implements IFastRules {
  const FastRules(
    this._config,
    this._trump, {
    this.trumps = const [4, 4, 3, 3],
    this.alone = const [5, 5, 5, 3],
  });

  final GameConfig _config;
  final ITrumpEvaluator _trump;

  /// Trumps needed by seat.
  final List<int> trumps;

  /// Other trumps needed by seat, holding the partner card.
  final List<int> alone;

  @override
  int trumpsNeeded(int seat, List<Card> hand) =>
      (hand.contains(_config.partnerCard) ? alone : trumps)[seat];

  @override
  int trumpsToPick(List<Card> hand) =>
      hand.where((c) => c != _config.partnerCard && _trump.isTrump(c)).length;

  @override
  bool isPick(int seat, List<Card> hand) =>
      trumpsToPick(hand) >= trumpsNeeded(seat, hand);

  @override
  bool isAlone(List<Card> hand) =>
      hand.every(_trump.isTrump) && hand.contains(_config.trumpOrder.first);
}
