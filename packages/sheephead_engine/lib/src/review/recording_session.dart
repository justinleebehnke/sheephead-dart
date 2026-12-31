import '../command.dto.dart';
import '../command_result.dto.dart';
import '../game_observer.interface.dart';
import '../game_session.interface.dart';
import '../phase_view.dto.dart';
import '../player_id.dart';
import '../player_view.dto.dart';
import 'hand_log.interface.dart';
import 'hand_record.dto.dart';

/// The game, with every hand kept as it was played so it can be reviewed.
/// Everyone at the table must play through this. It watches the game before
/// anyone else can, so each state is noted before any answer to it.
class RecordingSession implements IGameSession, IHandLog, IGameObserver {
  RecordingSession(this._inner, {this.keep}) {
    _inner.addObserver(this);
    _frames.add(HandFrameDto(table: _inner.spectatorView()));
  }

  final IGameSession _inner;

  /// How many finished hands to keep, the latest ones; null keeps them all.
  final int? keep;
  final List<HandRecordDto> _finished = [];
  final List<HandFrameDto> _frames = [];
  bool _isOver = false;
  CommandDto? _move;
  PlayerViewDto? _seenBefore;

  @override
  List<HandRecordDto> get finishedHands => List.unmodifiable(_finished);

  @override
  HandRecordDto? finishedHand(int number) =>
      _finished.where((h) => h.number == number).firstOrNull;

  @override
  CommandResultDto submit(CommandDto command) {
    // Noted first: the engine shows the state this leads to while it takes
    // the command.
    _seenBefore = _inner.viewFor(_actor(command));
    _move = command;
    final result = _inner.submit(command);
    if (result is Rejected && identical(_move, command)) _forgetMove();
    return result;
  }

  @override
  void onChanged() {
    final table = _inner.spectatorView();
    // The game's standings follow its last hand, already kept.
    if (_isOver && table.phase is GameResultPhaseViewDto) return;
    if (_isOver) {
      _frames.clear();
      _isOver = false;
    }
    _frames.add(
      HandFrameDto(table: table, move: _move, seenBefore: _seenBefore),
    );
    _forgetMove();
    _isOver = switch (table.phase) {
      AllPassPhaseViewDto() ||
      HandResultPhaseViewDto() ||
      LeasterResultPhaseViewDto() ||
      GameResultPhaseViewDto() => true,
      PickPhaseViewDto() ||
      BuryPhaseViewDto() ||
      StealPhaseViewDto() ||
      TrickPlayPhaseViewDto() ||
      TrickResultPhaseViewDto() => false,
    };
    if (!_isOver) return;
    _finished.add(
      HandRecordDto(number: table.dealNumber, frames: List.of(_frames)),
    );
    if (keep case final keep? when _finished.length > keep) {
      _finished.removeAt(0);
    }
  }

  void _forgetMove() {
    _move = null;
    _seenBefore = null;
  }

  PlayerId _actor(CommandDto command) => switch (command) {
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
