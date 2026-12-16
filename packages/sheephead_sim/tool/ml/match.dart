// Scratch: one CANDIDATE seat against three OPPONENT seats (see players.dart).
// Prints the candidate's average points a game.
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'ml_common.dart';
import 'players.dart';

class _Factory implements IAiFactory {
  _Factory(this.candidate, this.opponent);
  final String candidate, opponent;
  static const _base = AiFactory();
  @override
  ISheepheadAi createAi(AiKind kind, GameConfig c, {required int seed}) =>
      makeAi(kind == AiKind.random ? candidate : opponent, seed);
  @override
  IGameObserver createPlayer(IGameSession s, PlayerId id, ISheepheadAi ai) =>
      _base.createPlayer(s, id, ai);
  @override
  IAdvisor createAdvisor(GameConfig c) => _base.createAdvisor(c);

  @override
  IEqualCards createEqualCards(GameConfig c) => _base.createEqualCards(c);
}

void main(List<String> a) {
  final r = SimulationRunner(const EngineFactory(), _Factory(a[0], a[1])).run(
    SimulationRequestDto(
      config: config,
      seats: const [AiKind.random, AiKind.rules, AiKind.rules, AiKind.rules],
      games: int.parse(a[2]),
      seed: int.parse(a[3]),
    ),
  );
  final c = r.standings.firstWhere((s) => s.kind == AiKind.random);
  stdout.writeln(c.totalPoints / c.seatsPlayed);
}
