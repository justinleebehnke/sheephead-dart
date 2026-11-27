import 'command.dto.dart';
import 'event.dart';
import 'master_game_state.dart';

/// What a command amounts to in a given state: a refusal, or the event it
/// causes.
sealed class Interpretation {
  const Interpretation();
}

final class Refusal extends Interpretation {
  const Refusal(this.reason);
  final String reason;
}

final class Outcome extends Interpretation {
  const Outcome(this.event);
  final Event event;
}

abstract interface class ICommandInterpreter {
  /// Pure: validates [command] against [state] without changing anything.
  Interpretation interpret(MasterGameState state, CommandDto command);
}
