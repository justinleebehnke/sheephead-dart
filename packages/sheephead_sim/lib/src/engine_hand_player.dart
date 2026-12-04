import 'package:sheephead_engine/sheephead_engine.dart';

import 'hand_player.interface.dart';

/// Plays stand-alone hands on the real engine, the AI in every seat but the
/// watched one. The engine and the AI are deterministic for a seed, so a
/// line replays exactly.
class EngineHandPlayer implements IHandPlayer {
  const EngineHandPlayer(this._engines, this._ais, this._config);

  final IEngineFactory _engines;
  final IAiFactory _ais;
  final GameConfig _config;

  @override
  int playAi(int seed, int seat) => _play(seed, seat, null) ?? 0;

  @override
  int playStrong(int seed, int seat) =>
      _play(
        seed,
        seat,
        _ais.createAi(AiKind.strongest, _config, seed: seed + seat),
      ) ??
      0;

  @override
  int playNovice(int seed, int seat, int run) =>
      _play(
        seed,
        seat,
        _ais.createAi(AiKind.novice, _config, seed: seed * 1000 + run),
      ) ??
      0;

  /// The watched seat's score, or null if a command was refused and the
  /// hand stuck. [watched] plays the seat; the AI does when it is null.
  int? _play(int seed, int seat, ISheepheadAi? watched) {
    final session = _engines.createSession(
      _config,
      _engines.createShuffler(seed),
    );
    final me = PlayerId(seat);
    final players = [
      for (var i = 0; i < _config.seatCount; i++)
        _ais.createPlayer(
          session,
          PlayerId(i),
          i == seat && watched != null
              ? watched
              : _ais.createAi(AiKind.rules, _config, seed: seed + i),
        ),
    ];
    final driver = _FirstHand(session, me, players);
    session.addObserver(driver);
    driver.onChanged();
    return driver.points;
  }
}

/// Seats the players and stops the table once the first hand that is
/// played out is settled, noting the watched seat's score. A hand everyone
/// passes is redealt, so play goes on through it.
class _FirstHand implements IGameObserver {
  _FirstHand(this._session, this._me, this._players);

  final IGameSession _session;
  final PlayerId _me;
  final List<IGameObserver> _players;
  int? points;
  var _done = false;

  @override
  void onChanged() {
    if (_done) return;
    final v = _session.viewFor(_me);
    switch (v.phase) {
      case HandResultPhaseViewDto(:final results):
        _done = true;
        points = results.firstWhere((r) => r.id == _me).handPoints;
        return;
      case GameResultPhaseViewDto():
        _done = true;
        points = 0;
        return;
      default:
    }
    for (final p in _players) {
      if (_done) return;
      p.onChanged();
    }
  }
}
