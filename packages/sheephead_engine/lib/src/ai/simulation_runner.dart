import '../engine_factory.interface.dart';
import '../game_observer.interface.dart';
import '../phase_view.dto.dart';
import '../player_id.dart';
import 'ai_factory.interface.dart';
import 'ai_kind.dart';
import 'simulation.dto.dart';
import 'simulation_runner.interface.dart';

class SimulationRunner implements ISimulationRunner {
  const SimulationRunner(this._engines, this._ais);

  final IEngineFactory _engines;
  final IAiFactory _ais;

  @override
  SimulationResultDto run(SimulationRequestDto request) {
    final kinds = request.seats.toSet().toList();
    final points = {for (final kind in kinds) kind: 0};
    final wins = {for (final kind in kinds) kind: 0};
    final seatCount = request.seats.length;

    for (var game = 0; game < request.games; game++) {
      final seated = [
        for (var seat = 0; seat < seatCount; seat++)
          request.seats[(seat + game) % seatCount],
      ];
      final totals = _play(request, seated, seed: request.seed + game);
      final top = totals.reduce((a, b) => a > b ? a : b);
      for (var seat = 0; seat < seatCount; seat++) {
        final kind = seated[seat];
        points[kind] = points[kind]! + totals[seat];
        if (totals[seat] == top) wins[kind] = wins[kind]! + 1;
      }
    }

    return SimulationResultDto(
      games: request.games,
      standings: [
        for (final kind in kinds)
          KindStandingDto(
            kind: kind,
            seatsPlayed:
                request.games * request.seats.where((k) => k == kind).length,
            totalPoints: points[kind]!,
            gamesWon: wins[kind]!,
          ),
      ],
    );
  }

  /// Plays one game to the end and returns the final totals by seat.
  List<int> _play(
    SimulationRequestDto request,
    List<AiKind> seated, {
    required int seed,
  }) {
    final session = _engines.createSession(
      request.config,
      _engines.createShuffler(seed),
    );
    final players = <IGameObserver>[
      for (var seat = 0; seat < seated.length; seat++)
        _ais.createPlayer(
          session,
          PlayerId(seat),
          _ais.createAi(
            seated[seat],
            request.config,
            seed: seed * seated.length + seat,
          ),
        ),
    ];
    players.forEach(session.addObserver);
    // Nothing has been announced yet. One nudge each starts the game; from
    // there every snapshot prompts whoever must act, to the final standings.
    for (final player in players) {
      player.onChanged();
    }
    final phase = session.viewFor(const PlayerId(0)).phase;
    return [
      for (final standing in (phase as GameResultPhaseViewDto).standings)
        standing.runningTotal,
    ];
  }
}
