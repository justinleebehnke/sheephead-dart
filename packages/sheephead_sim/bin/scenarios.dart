import 'dart:convert';
import 'dart:io';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_sim/sheephead_sim.dart';

const _usage = '''
Usage: scenarios <first seed> <seeds to look at>

Finds decisions of the shipped AI worth a human's review and prints a
scenario file, e.g.  dart run bin/scenarios.dart 1 1000 > scenarios.json''';

/// Finds scenarios for players to review on this machine.
void main(List<String> args) {
  final first = args.length == 2 ? int.tryParse(args[0]) : null;
  final count = args.length == 2 ? int.tryParse(args[1]) : null;
  if (first == null || count == null || count < 1) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  final finder = ScenarioFinder(
    const EngineHandReplayer(EngineFactory(), AiFactory()),
    GameConfig.daily(),
  );
  final file = ScenarioFileDto(
    aiVersion: 'v9.1',
    scenarios: [
      for (var seed = first; seed < first + count; seed++) ?finder.find(seed),
    ],
  );
  stdout.writeln(
    jsonEncode(const ScenarioCodec(ProtocolCodec()).encodeFile(file)),
  );
}
