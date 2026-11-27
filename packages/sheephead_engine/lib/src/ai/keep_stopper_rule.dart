import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'play_rule.interface.dart';
import 'play_situation.dto.dart';
import 'rule_opinion.dto.dart';

/// Defenders: hold on to your best trump — your stopper — rather than
/// spending it on a trick with little in it. It is worth more later, when
/// it can stop the picker from running the table.
class KeepStopperRule implements IPlayRule {
  const KeepStopperRule(this._trump, {required int worthTaking})
    : _worthTaking = worthTaking;

  final ITrumpEvaluator _trump;
  final int _worthTaking;

  @override
  RuleOpinionDto? judge(PlaySituationDto situation, Card card) {
    if (situation.isLeading || situation.isOnPickingSide) return null;
    if (situation.trickPoints >= _worthTaking) return null;
    final rank = _trump.trumpRank(card);
    if (rank == null) return null;
    var trumpHeld = 0;
    for (final other in situation.hand) {
      final otherRank = _trump.trumpRank(other);
      if (otherRank == null) continue;
      trumpHeld++;
      if (otherRank > rank) return null;
    }
    if (trumpHeld < 2) return null;
    return const RuleOpinionDto(
      score: -15,
      reason: 'Keep your best trump as a stopper; this trick is not worth it.',
    );
  }
}
