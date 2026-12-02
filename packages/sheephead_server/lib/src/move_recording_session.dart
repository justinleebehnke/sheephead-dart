import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';

import 'move_log.interface.dart';

/// The game, with every accepted move noted down. Everyone at the table,
/// computer players included, plays through this, so the notes replay the
/// whole game exactly from its seed, whatever the AI code later becomes.
class MoveRecordingSession implements IGameSession, IMoveLog {
  MoveRecordingSession(this._inner, this._codec);

  final IGameSession _inner;
  final IProtocolCodec _codec;
  final List<Map<String, Object?>> _moves = [];

  @override
  List<Map<String, Object?>> get moves => List.unmodifiable(_moves);

  @override
  CommandResultDto submit(CommandDto command) {
    // Noted before the engine takes it: the engine tells its watchers while
    // it does, and a computer player's reply, or the archiving of a game
    // that just ended, must already find this move here.
    final move = {
      'seat': _seatOf(command).value,
      'command': _codec.encodeCommand(command),
    };
    _moves.add(move);
    final result = _inner.submit(command);
    if (result is! Accepted) _moves.remove(move);
    return result;
  }

  PlayerId _seatOf(CommandDto command) => switch (command) {
    PassCommandDto(:final playerId) ||
    PickCommandDto(:final playerId) ||
    BuryCommandDto(:final playerId) ||
    StealCommandDto(:final playerId) ||
    DeclineStealCommandDto(:final playerId) ||
    PlayCardCommandDto(:final playerId) => playerId,
  };

  @override
  void addObserver(IGameObserver observer) => _inner.addObserver(observer);

  @override
  void removeObserver(IGameObserver observer) =>
      _inner.removeObserver(observer);

  @override
  PlayerViewDto viewFor(PlayerId id) => _inner.viewFor(id);

  @override
  PlayerViewDto spectatorView() => _inner.spectatorView();
}
