import 'dealer.interface.dart';
import 'event.dart';
import 'game_config.dart';
import 'game_flow.interface.dart';
import 'master_game_state.dart';

/// Moves the game through the phases nobody has to act in: the opening deal,
/// a finished trick, a settled hand, a passed-out hand.
class GameFlow implements IGameFlow {
  const GameFlow(this._config, this._dealer);

  final GameConfig _config;
  final IDealer _dealer;

  @override
  Event? next(MasterGameState state) {
    return switch (state.phase) {
      InternalPhase.notDealt => _dealer.deal(dealerIndex: 0),
      // Everyone passed: the same dealer deals again.
      InternalPhase.allPass => _dealer.deal(dealerIndex: state.dealerIndex),
      InternalPhase.trickResult => const TrickCollectedEvent(),
      InternalPhase.handResult || InternalPhase.leasterResult =>
        _isGameOver(state)
            ? const GameEndedEvent()
            : _dealer.deal(
                dealerIndex: (state.dealerIndex + 1) % _config.playerCount,
              ),
      InternalPhase.pick ||
      InternalPhase.bury ||
      InternalPhase.steal ||
      InternalPhase.trickPlay ||
      InternalPhase.gameResult => null,
    };
  }

  bool _isGameOver(MasterGameState state) {
    final isScheduleDone =
        state.handsPlayed >= _config.roundsPerGame * _config.playerCount;
    return switch (_config.gameEnd) {
      GameEndRule.endOnSchedule => isScheduleDone,
      GameEndRule.playOutDoubles => isScheduleDone && state.pendingDoubles == 0,
    };
  }
}
