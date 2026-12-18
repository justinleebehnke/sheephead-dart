import 'package:sheephead_engine/sheephead_engine.dart';

import 'ai_scorer.interface.dart';

/// The AI's score on a ranked hand: the engine replays it from its seed
/// with the AI in the player's seat from the first decision, under the
/// rules a ranked table deals by (the daily match's).
class ReplayAiScorer implements IAiScorer {
  const ReplayAiScorer(this._replayer);

  final IHandReplayer _replayer;

  @override
  int aiPoints(int seed, int seat) => _replayer
      .replay(GameConfig.daily(), seed, seat, const [], switchAt: 0)
      .points;
}
