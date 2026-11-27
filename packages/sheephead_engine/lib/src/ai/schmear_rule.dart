import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'hand_evaluator.interface.dart';
import 'play_rule.interface.dart';
import 'play_situation.dto.dart';
import 'rule_opinion.dto.dart';

/// When your side is taking the trick, give it points — but not a card you
/// need to win tricks with later.
class SchmearRule implements IPlayRule {
  const SchmearRule(this._trump, this._hands);

  final ITrumpEvaluator _trump;
  final IHandEvaluator _hands;

  @override
  RuleOpinionDto? judge(PlaySituationDto situation, Card card) {
    if (!situation.isTeammateWinning) return null;
    final points = _trump.cardPoints(card);
    final cost = _trump.isTrump(card) ? 4 * _hands.cardStrength(card) : 0;
    // With players still to come the trick is not safe yet.
    final confidence = situation.isLastToPlay ? 2 : 1;
    return RuleOpinionDto(
      score: confidence * points - cost,
      reason: points > 0
          ? 'Your side is winning this trick, so add points to it.'
          : 'Your side is winning this trick; keep your strong cards.',
    );
  }
}
