import 'dart:math';

import 'hand_analysis.dto.dart';
import 'hand_oracle.interface.dart';
import 'hand_player.interface.dart';

/// Plays one seat of a hand with players of different strengths: the
/// rules AI, the strongest AI and several novices.
class HandOracle implements IHandOracle {
  const HandOracle(this._hand, {this.noviceRuns = 30});

  final IHandPlayer _hand;

  /// Novices averaged for the novice score.
  final int noviceRuns;

  @override
  HandAnalysisDto analyse(int seed, int seat) {
    final ai = _hand.playAi(seed, seat);
    final strong = _hand.playStrong(seed, seat);
    final novices = [
      for (var run = 0; run < noviceRuns; run++)
        _hand.playNovice(seed, seat, run),
    ];
    final mean = novices.isEmpty
        ? 0.0
        : novices.fold(0, (a, n) => a + n) / novices.length;
    final variance = novices.isEmpty
        ? 0.0
        : novices.fold(0.0, (a, n) => a + (n - mean) * (n - mean)) /
              novices.length;
    return HandAnalysisDto(
      ai: ai,
      strong: strong,
      novice: mean,
      noviceSpread: sqrt(variance),
      best: [ai, strong, ...novices].reduce(max),
    );
  }
}
