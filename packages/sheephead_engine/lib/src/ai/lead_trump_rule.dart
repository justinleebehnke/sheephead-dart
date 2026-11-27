import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'hand_evaluator.interface.dart';
import 'play_rule.interface.dart';
import 'play_situation.dto.dart';
import 'rule_opinion.dto.dart';

/// Picking side: lead trump, strongest first, to strip the defenders' trump.
class LeadTrumpRule implements IPlayRule {
  const LeadTrumpRule(this._trump, this._hands);

  final ITrumpEvaluator _trump;
  final IHandEvaluator _hands;

  @override
  RuleOpinionDto? judge(PlaySituationDto situation, Card card) {
    if (!situation.isLeading || !situation.isOnPickingSide) return null;
    if (!_trump.isTrump(card)) return null;
    return RuleOpinionDto(
      score: 30 + 3 * _hands.cardStrength(card),
      reason: 'The picking side leads trump to draw out the defenders\' trump.',
    );
  }
}
