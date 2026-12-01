// Scratch: v6 self-play; every card-play decision with a real choice is
// written as [label byte, 280 feature bytes (value * 255)].
import 'dart:io';
import 'dart:typed_data';

import 'package:sheephead_engine/sheephead_engine.dart';

import 'ml_common.dart';

void main(List<String> a) {
  final games = int.parse(a[0]), seed = int.parse(a[1]);
  final out = File(a[2]).openSync(mode: FileMode.write);
  final reader = tableReader();
  const ef = EngineFactory();
  const af = AiFactory();
  var rows = 0;
  final buf = BytesBuilder();
  for (var g = 0; g < games; g++) {
    final s = ef.createSession(config, ef.createShuffler(seed + g));
    final ps = [
      for (var i = 0; i < 4; i++)
        af.createPlayer(s, PlayerId(i), () {
          final base = af.createAi(
            AiKind.rules,
            config,
            seed: (seed + g) * 4 + i,
          );
          return PlayOverrideAi(base, (v) {
            final cmd = base.decidePlay(v);
            final p = v.phase as TrickPlayPhaseViewDto;
            if (p.legalCards.length > 1) {
              final f = encode(v, p, reader.read(v, p));
              final row = Uint8List(1 + featureCount);
              row[0] = cardIndex[(cmd as PlayCardCommandDto).card]!;
              for (var j = 0; j < featureCount; j++) {
                row[j + 1] = (f[j].clamp(0, 1) * 255).round();
              }
              buf.add(row);
              rows++;
            }
            return cmd;
          });
        }()),
    ];
    ps.forEach(s.addObserver);
    for (final p in ps) {
      p.onChanged();
    }
    if (buf.length > 1 << 22) out.writeFromSync(buf.takeBytes());
  }
  out.writeFromSync(buf.takeBytes());
  out.closeSync();
  stdout.writeln('$rows rows');
}
