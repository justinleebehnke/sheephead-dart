import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'hand_evaluator.interface.dart';
import 'play_rule.interface.dart';
import 'play_situation.dto.dart';
import 'rule_opinion.dto.dart';

/// When the other side is taking the trick and you can beat it, do — as
/// cheaply as possible if you play last, firmly if others still follow.
class TakeTrickRule implements IPlayRule {
  const TakeTrickRule(this._trump, this._hands);

  final ITrumpEvaluator _trump;
  final IHandEvaluator _hands;

  @override
  RuleOpinionDto? judge(PlaySituationDto situation, Card card) {
    if (situation.isLeading || situation.isTeammateWinning) return null;
    if (!situation.winningCards.contains(card)) return null;
    final gain = situation.trickPoints + _trump.cardPoints(card);
    final power = (_trump.trumpRank(card) ?? -1) + _hands.cardStrength(card);
    return RuleOpinionDto(
      score: 20 + gain + (situation.isLastToPlay ? -power : power ~/ 2),
      reason: situation.isLastToPlay
          ? 'You play last: take the trick with the cheapest card that wins.'
          : 'Take the trick from the other side.',
    );
  }
}
