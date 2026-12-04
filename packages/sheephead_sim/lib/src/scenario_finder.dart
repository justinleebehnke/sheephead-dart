import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'scenario_finder.interface.dart';

/// Replays the hand with the AI in the seat, then once for every other
/// option at each of its decisions: the AI's own moves before it, the AI
/// playing on after. The change that gains most, if it gains at least
/// [minImpact], is the scenario. Changing one decision, not searching
/// every line, leaves out lines that win only by "knowing" the rest of
/// the hand.
class ScenarioFinder implements IScenarioFinder {
  const ScenarioFinder(this._replayer, this._config, {this.minImpact = 10});

  final IHandReplayer _replayer;
  final GameConfig _config;
  final int minImpact;

  static const _seats = 4;

  @override
  ScenarioDto? find(int seed) {
    final seat = seed % _seats;
    final ai = _replayer.replay(_config, seed, seat, const []);
    ScenarioDto? best;
    for (final (i, decision) in ai.decisions.indexed) {
      final before = [for (final d in ai.decisions.take(i)) d.played];
      for (final option in decision.options) {
        final line = _replayer.replay(_config, seed, seat, [
          ...before,
          option,
        ], switchAt: i + 1);
        if (line.decisions[i].isAsAi) continue;
        final gain = line.points - ai.points;
        if (gain < minImpact) continue;
        if (best != null && line.points <= best.betterPoints) continue;
        best = ScenarioDto(
          seed: seed,
          seat: seat,
          decision: i,
          aiChoice: decision.aiChoice,
          better: option,
          aiPoints: ai.points,
          betterPoints: line.points,
        );
      }
    }
    return best;
  }
}
