// Scratch: a duplicate-deal duel. Each deal is played eight times: the
// CANDIDATE in each of the four seats, then the CONTROL in each seat, the
// other three seats always OPPONENT. Seat luck and card luck cancel: the
// per-deal score is the candidate's average over the four seats minus the
// control's. Prints one line per deal (that difference), for duel.sh to
// sum into a mean and a 95% confidence interval.
//
//   duplicate CANDIDATE CONTROL OPPONENT DEALS FIRST_SEED
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'ml_common.dart';
import 'players.dart';

const _engines = EngineFactory();
const _ais = AiFactory();

void main(List<String> a) {
  final candidate = a[0], control = a[1], opponent = a[2];
  final deals = int.parse(a[3]), first = int.parse(a[4]);
  final out = StringBuffer();
  for (var deal = first; deal < first + deals; deal++) {
    var diff = 0;
    for (var seat = 0; seat < 4; seat++) {
      diff += _play(candidate, opponent, seat, deal);
      diff -= _play(control, opponent, seat, deal);
    }
    out.writeln(diff / 4);
  }
  stdout.write(out);
}

/// One game on deal [seed] with [spec] in [seat]; returns its final total.
/// Every seat's AI is seeded from the deal and the seat alone, so the
/// opponents behave the same whoever sits in [seat].
int _play(String spec, String opponent, int seat, int seed) {
  final session = _engines.createSession(config, _engines.createShuffler(seed));
  final players = [
    for (var s = 0; s < 4; s++)
      _ais.createPlayer(
        session,
        PlayerId(s),
        makeAi(s == seat ? spec : opponent, seed * 4 + s),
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
