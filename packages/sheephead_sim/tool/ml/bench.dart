import 'dart:io';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'ml_common.dart';
import 'players.dart';

void main(List<String> a) {
  final views = <PlayerViewDto>[];
  const ef = EngineFactory();
  final s = ef.createSession(config, ef.createShuffler(3));
  final ps = [
    for (var i = 0; i < 4; i++)
      const AiFactory().createPlayer(
        s,
        PlayerId(i),
        PlayOverrideAi(makeAi('v6', i), (v) {
          views.add(v);
          return makeAi('v6', i).decidePlay(v);
        }),
      ),
  ];
  ps.forEach(s.addObserver);
  for (final p in ps) {
    p.onChanged();
  }
  final reader = tableReader();
  final net = Mlp.load('${a[0]}/weights_s2_a.json');
  for (final (name, f) in <(String, void Function(PlayerViewDto))>[
    ('v6', (v) => policy('v6', 1)(v)),
    (
      'v6 reused',
      () {
        final p = policy('v6', 1);
        return (PlayerViewDto v) => p(v);
      }(),
    ),
    ('partnerReader', (v) => partnerReader.estimate(v)),
    ('tableReader', (v) => reader.read(v, v.phase as TrickPlayPhaseViewDto)),
    (
      'encode',
      (v) => encode(
        v,
        v.phase as TrickPlayPhaseViewDto,
        reader.read(v, v.phase as TrickPlayPhaseViewDto),
      ),
    ),
    (
      'forward',
      (v) => net.forward(
        encode(
          v,
          v.phase as TrickPlayPhaseViewDto,
          reader.read(v, v.phase as TrickPlayPhaseViewDto),
        ),
      ),
    ),
  ]) {
    final sw = Stopwatch()..start();
    for (var r = 0; r < 5; r++) {
      for (final v in views) {
        f(v);
      }
    }
    stdout.writeln(
      '$name ${(sw.elapsedMicroseconds / (5 * views.length)).toStringAsFixed(1)} us',
    );
  }
}
