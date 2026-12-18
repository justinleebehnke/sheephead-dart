// Scratch (Epic K.1): how many ranked hands tell players apart? Each deal is
// a one-hand daily-style game (all-pass redealt). PLAYER sits in one seat
// (the deal's seed mod 4) against three of the current AI; then the AI
// plays that seat instead, against the same opponents seeded the same way.
// Prints one line a hand: the player's points, and their points less the
// AI's on the same deal and seat (points against the AI).
//
//   ranked_variance PLAYER HANDS FIRST_SEED
//
// PLAYER is any players.dart spec, or `novice` (AiKind.novice).
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'players.dart';

const _engines = EngineFactory();
const _ais = AiFactory();
final _config = GameConfig.daily();

void main(List<String> a) {
  final player = a[0];
  final hands = int.parse(a[1]), first = int.parse(a[2]);
  final out = StringBuffer();
  for (var seed = first; seed < first + hands; seed++) {
    final seat = seed % 4;
    final mine = _play(player, seat, seed);
    final ai = _play('cur', seat, seed);
    out.writeln('$mine ${mine - ai}');
  }
  stdout.write(out);
}

ISheepheadAi _ai(String spec, int seed) => spec == 'novice'
    ? _ais.createAi(AiKind.novice, _config, seed: seed)
    : makeAi(spec, seed);

/// One hand on deal [seed] with [spec] in [seat]; [seat]'s points.
int _play(String spec, int seat, int seed) {
  final session = _engines.createSession(
    _config,
    _engines.createShuffler(seed),
  );
  final players = [
    for (var s = 0; s < 4; s++)
      _ais.createPlayer(
        session,
        PlayerId(s),
        _ai(s == seat ? spec : 'cur', seed * 4 + s),
      ),
  ];
  players.forEach(session.addObserver);
  for (final p in players) {
    p.onChanged();
  }
  final phase =
      session.viewFor(const PlayerId(0)).phase as GameResultPhaseViewDto;
  return phase.standings[seat].runningTotal;
}
