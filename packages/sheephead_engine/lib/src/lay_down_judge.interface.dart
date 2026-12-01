import 'master_game_state.dart';

abstract interface class ILayDownJudge {
  /// The seat certain to take every remaining trick of the hand, judged from
  /// what that seat has seen, once the trick just taken in [state] is
  /// collected; null when nobody is.
  int? layingDown(MasterGameState state);
}
