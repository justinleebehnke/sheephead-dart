import 'master_game_state.dart';

/// The settlement of a finished Leaster.
class LeasterOutcome {
  const LeasterOutcome({required this.points, required this.winnerIndex});

  /// By seat. Always sums to zero.
  final List<int> points;

  /// Null when players tie for the fewest points: nobody is paid.
  final int? winnerIndex;
}

abstract interface class ILeasterScorer {
  /// Settles a Leaster whose tricks have all been taken.
  LeasterOutcome score(MasterGameState state);
}
