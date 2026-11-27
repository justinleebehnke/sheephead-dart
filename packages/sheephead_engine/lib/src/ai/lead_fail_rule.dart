import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'play_rule.interface.dart';
import 'play_situation.dto.dart';
import 'rule_opinion.dto.dart';

/// Defenders: lead fail, never trump, so the picker has to spend trump to
/// win tricks. An ace is the best fail lead; otherwise risk as little as
/// possible.
class LeadFailRule implements IPlayRule {
  const LeadFailRule(this._trump);

  final ITrumpEvaluator _trump;

  @override
  RuleOpinionDto? judge(PlaySituationDto situation, Card card) {
    if (!situation.isLeading || situation.isOnPickingSide) return null;
    if (_trump.isTrump(card)) return null;
    if (card.rank == Rank.ace) {
      return const RuleOpinionDto(
        score: 40,
        reason: 'A fail ace is the strongest lead a defender has.',
      );
    }
    return RuleOpinionDto(
      score: 30 - _trump.cardPoints(card),
      reason: 'Defenders lead fail and make the picker spend trump on it.',
    );
  }
}
