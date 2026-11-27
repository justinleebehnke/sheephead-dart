import 'hand_outcome.dart';
import 'master_game_state.dart';

abstract interface class IHandScorer {
  /// Settles a hand whose tricks have all been taken.
  HandOutcome score(MasterGameState state);
}
