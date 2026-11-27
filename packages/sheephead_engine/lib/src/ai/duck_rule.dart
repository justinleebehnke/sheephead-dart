import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'hand_evaluator.interface.dart';
import 'play_rule.interface.dart';
import 'play_situation.dto.dart';
import 'rule_opinion.dto.dart';

/// When the other side is taking the trick and this card cannot beat it,
/// lose as little as possible: no points, no useful trump.
class DuckRule implements IPlayRule {
  const DuckRule(this._trump, this._hands);

  final ITrumpEvaluator _trump;
  final IHandEvaluator _hands;

  @override
  RuleOpinionDto? judge(PlaySituationDto situation, Card card) {
    if (situation.isLeading || situation.isTeammateWinning) return null;
    if (situation.winningCards.contains(card)) return null;
    return RuleOpinionDto(
      score: -_trump.cardPoints(card) - 2 * _hands.cardStrength(card),
      reason: 'You cannot win this trick, so give away as little as possible.',
    );
  }
}
