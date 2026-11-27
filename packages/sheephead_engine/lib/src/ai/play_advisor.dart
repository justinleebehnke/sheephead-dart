import '../card.dart';
import '../command.dto.dart';
import '../phase_view.dto.dart';
import '../player_view.dto.dart';
import 'advice.dto.dart';
import 'advisor.interface.dart';
import 'play_analyst.interface.dart';
import 'play_rule.interface.dart';
import 'play_situation.dto.dart';

/// Plays the legal card the rules like best. The picking side and the
/// defenders each bring their own rule set.
class PlayAdvisor implements IAdvisor {
  const PlayAdvisor(this._analyst, this._pickerRules, this._defenderRules);

  final IPlayAnalyst _analyst;
  final List<IPlayRule> _pickerRules;
  final List<IPlayRule> _defenderRules;

  @override
  AdviceDto advise(PlayerViewDto view) {
    final phase = view.phase as TrickPlayPhaseViewDto;
    final situation = _analyst.analyze(view, phase);
    final rules = situation.isOnPickingSide ? _pickerRules : _defenderRules;

    var best = phase.legalCards.first;
    var bestScore = _score(rules, situation, best);
    for (final card in phase.legalCards.skip(1)) {
      final score = _score(rules, situation, card);
      if (score > bestScore) {
        best = card;
        bestScore = score;
      }
    }

    return AdviceDto(
      command: PlayCardCommandDto(playerId: view.id, card: best),
      summary: 'Play ${best.label}',
      reasons: [for (final rule in rules) ?rule.judge(situation, best)?.reason],
    );
  }

  int _score(List<IPlayRule> rules, PlaySituationDto situation, Card card) {
    var total = 0;
    for (final rule in rules) {
      total += rule.judge(situation, card)?.score ?? 0;
    }
    return total;
  }
}
