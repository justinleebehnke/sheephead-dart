import '../game_config.dart';
import 'ai_kind.dart';

class SimulationRequestDto {
  const SimulationRequestDto({
    required this.config,
    required this.seats,
    required this.games,
    required this.seed,
  });

  final GameConfig config;

  /// One AI kind per seat. Seats rotate every game, so each kind sits in
  /// every position equally often.
  final List<AiKind> seats;
  final int games;
  final int seed;
}

class SimulationResultDto {
  const SimulationResultDto({required this.games, required this.standings});

  final int games;

  /// One entry per distinct AI kind, in the order first seated.
  final List<KindStandingDto> standings;
}

class KindStandingDto {
  const KindStandingDto({
    required this.kind,
    required this.seatsPlayed,
    required this.totalPoints,
    required this.gamesWon,
  });

  final AiKind kind;

  /// Games × the number of seats this kind occupied.
  final int seatsPlayed;
  final int totalPoints;

  /// Seat-games that finished with the highest total, ties included.
  final int gamesWon;
}
