import 'dart:convert';
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_sim/sheephead_sim.dart';

const _usage = '''
Usage: daily <date YYYY-MM-DD> <first seed> <seeds to look at>

Chooses a day of the daily match against the shipped AI and prints its day
file, e.g.  dart run bin/daily.dart 2026-12-04 1000 400 > 2026-12-04.json''';

/// Chooses a day of the daily match on this machine.
void main(List<String> args) {
  final first = args.length == 3 ? int.tryParse(args[1]) : null;
  final count = args.length == 3 ? int.tryParse(args[2]) : null;
  if (first == null || count == null || count < 1) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  final oracle = HandOracle(
    EngineHandPlayer(
      const EngineFactory(),
      const AiFactory(),
      GameConfig.daily(),
    ),
  );
  final day = DayChooser(
    oracle,
    aiVersion: 'v11',
  ).choose(args[0], first, count);
  stdout.writeln(jsonEncode(const DailyDayCodec().encodeDay(day)));
}
