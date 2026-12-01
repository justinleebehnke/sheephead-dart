import 'package:sheephead_engine/sheephead_engine.dart';

import 'autopilots.interface.dart';
import 'table_journal.interface.dart';

/// Plays seats for players who stepped away, with the rules AI. Its moves
/// are journaled like a person's, so a restart replays them exactly rather
/// than asking the AI again.
class SessionAutopilots implements IAutopilots {
  SessionAutopilots(
    this._ais,
    this._session,
    this._journal,
    this._config,
    this._seed,
  );

  final IAiFactory _ais;
  final IGameSession _session;
  final ITableJournal _journal;
  final GameConfig _config;
  final int _seed;
  final Map<int, IGameObserver> _engaged = {};

  @override
  bool isEngaged(int seat) => _engaged.containsKey(seat);

  @override
  void engage(int seat) {
    if (isEngaged(seat)) return;
    _journal.recordAutopilot(seat, isOn: true);
    resume(seat);
  }

  @override
  void resume(int seat) {
    if (isEngaged(seat)) return;
    final player = _ais.createPlayer(
      _JournaledSeat(_session, _journal, seat),
      PlayerId(seat),
      _ais.createAi(AiKind.rules, _config, seed: _seed + seat),
    );
    _engaged[seat] = player;
    _session.addObserver(player);
    player.onChanged();
  }

  @override
  void playOnce(int seat) => _ais
      .createPlayer(
        _JournaledSeat(_session, _journal, seat),
        PlayerId(seat),
        _ais.createAi(AiKind.rules, _config, seed: _seed + seat),
      )
      .onChanged();

  @override
  void release(int seat) {
    final player = _engaged.remove(seat);
    if (player == null) return;
    _session.removeObserver(player);
    _journal.recordAutopilot(seat, isOn: false);
  }
}

/// The session as one seat's autopilot sees it: every accepted move is
/// journaled for that seat.
class _JournaledSeat implements IGameSession {
  _JournaledSeat(this._session, this._journal, this._seat);

  final IGameSession _session;
  final ITableJournal _journal;
  final int _seat;

  @override
  void addObserver(IGameObserver observer) => _session.addObserver(observer);

  @override
  void removeObserver(IGameObserver observer) =>
      _session.removeObserver(observer);

  @override
  PlayerViewDto viewFor(PlayerId id) => _session.viewFor(id);

  @override
  PlayerViewDto spectatorView() => _session.spectatorView();

  @override
  CommandResultDto submit(CommandDto command) {
    final result = _session.submit(command);
    if (result is Accepted) _journal.recordCommand(_seat, command);
    return result;
  }
}
