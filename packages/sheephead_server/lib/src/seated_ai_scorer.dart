import 'package:sheephead_engine/sheephead_engine.dart';

import 'ai_scorer.interface.dart';

/// The score of any kind of AI on a stand-alone hand: it sits in the
/// player's seat and the rules AI in the others, dealt and seeded as at a
/// tournament table.
class SeatedAiScorer implements IAiScorer {
  const SeatedAiScorer(this._engines, this._ais, this._kind);

  final IEngineFactory _engines;
  final IAiFactory _ais;
  final AiKind _kind;

  @override
  int aiPoints(int seed, int seat) {
    final config = GameConfig.daily();
    final session = _engines.createSession(
      config,
      _engines.createShuffler(seed),
    );
    final players = [
      for (var i = 0; i < config.seatCount; i++)
        _ais.createPlayer(
          session,
          PlayerId(i),
          _ais.createAi(
            i == seat ? _kind : AiKind.rules,
            config,
            seed: seed + i,
          ),
        ),
    ];
    players.forEach(session.addObserver);
    for (final player in players) {
      player.onChanged();
    }
    return switch (session.viewFor(PlayerId(seat)).phase) {
      GameResultPhaseViewDto(:final standings) =>
        standings.firstWhere((s) => s.id == PlayerId(seat)).runningTotal,
      _ => 0,
    };
  }
}
