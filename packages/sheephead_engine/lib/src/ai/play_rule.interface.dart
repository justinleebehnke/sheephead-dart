import '../card.dart';
import 'play_situation.dto.dart';
import 'rule_opinion.dto.dart';

/// A piece of playing knowledge that both scores a card and explains itself,
/// so the same rule drives the AI and coaches a human.
abstract interface class IPlayRule {
  /// This rule's opinion on playing [card], or null when it has none.
  RuleOpinionDto? judge(PlaySituationDto situation, Card card);
}
