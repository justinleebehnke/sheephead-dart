import 'game_config.dart';
import 'leaster_scorer.interface.dart';
import 'master_game_state.dart';
import 'seat_order.interface.dart';

/// The fewest card points wins, collecting one point (two on a doubles hand)
/// from every other player. The blind belongs to nobody. A tie for the
/// fewest pays nothing.
class LeasterScorer implements ILeasterScorer {
  const LeasterScorer(this._config, this._order);

  final GameConfig _config;
  final ISeatOrder _order;

  @override
  LeasterOutcome score(MasterGameState state) {
    final count = _config.seatCount;
    bool plays(int seat) =>
        !_order.isSittingOut(seat, dealer: state.dealerIndex);
    final points = List.filled(count, 0);
    final tricks = List.filled(count, 0);
    for (final trick in state.completedTricks) {
      points[trick.winnerIndex] += trick.points;
      tricks[trick.winnerIndex]++;
    }
    final eligible = [
      for (var seat = 0; seat < count; seat++)
        if (plays(seat) &&
            (tricks[seat] > 0 || _config.isLeasterTricklessWinAllowed))
          seat,
    ];
    final fewest = eligible
        .map((s) => points[s])
        .reduce((a, b) => a < b ? a : b);
    final lowest = eligible.where((s) => points[s] == fewest).toList();
    if (lowest.length != 1) {
      return LeasterOutcome(points: List.filled(count, 0), winnerIndex: null);
    }
    final winner = lowest.single;
    final unit = state.isDoublesHand ? 2 : 1;
    return LeasterOutcome(
      points: [
        for (var seat = 0; seat < count; seat++)
          if (seat == winner)
            unit * (_config.playerCount - 1)
          else if (plays(seat))
            -unit
          else
            0,
      ],
      winnerIndex: winner,
    );
  }
}
