// Scratch: replay the daily-oracle seeds (one stand-alone hand each, K♦
// doubles off, seat = seed % 4) with SEAT in the watched seat and OPPONENT
// in the other three, printing "seed points" per line.
//
//   replay SEAT OPPONENT FIRST COUNT
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'players.dart';

final _config = GameConfig.spitzer4(isRoundOfDoublesCutEnabled: false);

void main(List<String> a) {
  final first = int.parse(a[2]), count = int.parse(a[3]);
  for (var s = first; s < first + count; s++) {
    stdout.writeln('$s ${_play(s, a[0], a[1])}');
  }
}

class _Driver implements IGameObserver {
  _Driver(this._session, this._seat, this._players);
  final IGameSession _session;
  final PlayerId _seat;
  final List<IGameObserver> _players;
  int? points;

  @override
  void onChanged() {
    if (points != null) return;
    final v = _session.viewFor(_seat);
    switch (v.phase) {
      case HandResultPhaseViewDto(:final results):
        points = results.firstWhere((r) => r.id == _seat).handPoints;
        return;
      case AllPassPhaseViewDto() || GameResultPhaseViewDto():
        points = 0;
        return;
      default:
    }
    for (final p in _players) {
      if (points != null) return;
      p.onChanged();
    }
  }
}

int _play(int seed, String seatSpec, String opponentSpec) {
  const engines = EngineFactory();
  const ais = AiFactory();
  final seat = PlayerId(seed % 4);
  final session = engines.createSession(_config, engines.createShuffler(seed));
  final players = [
    for (var i = 0; i < 4; i++)
      ais.createPlayer(
        session,
        PlayerId(i),
        makeAi(i == seat.value ? seatSpec : opponentSpec, seed * 4 + i),
      ),
  ];
  final driver = _Driver(session, seat, players);
  session.addObserver(driver);
  driver.onChanged();
  return driver.points ?? 0;
}
