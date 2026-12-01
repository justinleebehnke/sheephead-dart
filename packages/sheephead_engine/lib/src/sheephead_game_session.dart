import 'command.dto.dart';
import 'command_interpreter.interface.dart';
import 'command_result.dto.dart';
import 'event.dart';
import 'event_reducer.interface.dart';
import 'game_flow.interface.dart';
import 'game_observer.interface.dart';
import 'game_session.interface.dart';
import 'master_game_state.dart';
import 'player_id.dart';
import 'player_view.dto.dart';
import 'view_projector.interface.dart';

/// The single owner of the game state. It folds events into the state,
/// queues a snapshot after every event, and announces the snapshots to its
/// observers strictly one at a time and in order — so every observer sees
/// every state the game moved through, even when an observer answers a
/// snapshot by submitting the next command.
final class SheepheadGameSession implements IGameSession {
  SheepheadGameSession(
    this._interpreter,
    this._reducer,
    this._flow,
    this._projector,
  ) {
    _settle();
    _shown = _state;
    _snapshots.clear();
  }

  final ICommandInterpreter _interpreter;
  final IEventReducer _reducer;
  final IGameFlow _flow;
  final IViewProjector _projector;

  final List<IGameObserver> _observers = [];
  final List<MasterGameState> _snapshots = [];
  MasterGameState _state = const MasterGameState();
  MasterGameState _shown = const MasterGameState();
  bool _isAnnouncing = false;

  @override
  void addObserver(IGameObserver observer) => _observers.add(observer);

  @override
  void removeObserver(IGameObserver observer) => _observers.remove(observer);

  @override
  PlayerViewDto viewFor(PlayerId id) => _projector.project(_shown, id);

  @override
  PlayerViewDto spectatorView() => _projector.spectate(_shown);

  @override
  CommandResultDto submit(CommandDto command) {
    switch (_interpreter.interpret(_state, command)) {
      case Refusal(:final reason):
        return Rejected(reason);
      case Outcome(:final event):
        _fold(event);
        _settle();
        _announce();
        return const Accepted();
    }
  }

  void _fold(Event event) {
    _state = _reducer.apply(_state, event);
    _snapshots.add(_state);
  }

  /// Runs the game forward to the next state that needs a command.
  void _settle() {
    for (var e = _flow.next(_state); e != null; e = _flow.next(_state)) {
      _fold(e);
    }
  }

  void _announce() {
    if (_isAnnouncing) return;
    _isAnnouncing = true;
    while (_snapshots.isNotEmpty) {
      _shown = _snapshots.removeAt(0);
      for (final observer in List.of(_observers)) {
        observer.onChanged();
      }
    }
    _isAnnouncing = false;
  }
}
