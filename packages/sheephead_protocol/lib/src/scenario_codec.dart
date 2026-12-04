import 'package:sheephead_engine/sheephead_engine.dart';

import 'protocol_codec.interface.dart';
import 'scenario.dto.dart';
import 'scenario_codec.interface.dart';

class ScenarioCodec implements IScenarioCodec {
  const ScenarioCodec(this._protocol);

  final IProtocolCodec _protocol;

  @override
  Map<String, Object?> encodeFile(ScenarioFileDto file) => {
    'aiVersion': file.aiVersion,
    'scenarios': [
      for (final s in file.scenarios)
        {
          'seed': s.seed,
          'seat': s.seat,
          'decision': s.decision,
          'aiChoice': _protocol.encodeCommand(s.aiChoice),
          'better': _protocol.encodeCommand(s.better),
          'aiPoints': s.aiPoints,
          'betterPoints': s.betterPoints,
          if (s.lookAhead case final verdict?) 'lookAhead': verdict.name,
        },
    ],
  };

  @override
  ScenarioFileDto? decodeFile(Object? json) {
    if (json is! Map) return null;
    final version = json['aiVersion'], scenarios = json['scenarios'];
    if (version is! String || scenarios is! List) return null;
    final read = <ScenarioDto>[];
    for (final s in scenarios) {
      if (s is! Map) return null;
      final seed = s['seed'], seat = s['seat'], decision = s['decision'];
      final aiPoints = s['aiPoints'], betterPoints = s['betterPoints'];
      if (seed is! int || seat is! int || decision is! int) return null;
      if (aiPoints is! int || betterPoints is! int) return null;
      final aiChoice = _protocol.decodeCommand(s['aiChoice'], PlayerId(seat));
      final better = _protocol.decodeCommand(s['better'], PlayerId(seat));
      if (aiChoice == null || better == null) return null;
      read.add(
        ScenarioDto(
          seed: seed,
          seat: seat,
          decision: decision,
          aiChoice: aiChoice,
          better: better,
          aiPoints: aiPoints,
          betterPoints: betterPoints,
          lookAhead: LookAheadVerdict.values
              .where((v) => v.name == s['lookAhead'])
              .firstOrNull,
        ),
      );
    }
    return ScenarioFileDto(aiVersion: version, scenarios: read);
  }
}
