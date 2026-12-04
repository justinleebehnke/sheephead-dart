@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

void main() {
  test('bin/scenarios.dart writes a scenario file, each scenario gaining '
      'at least 10 points', () async {
    // When
    final run = await Process.run('dart', [
      'run',
      'bin/scenarios.dart',
      '1',
      '40',
    ]);

    // Then
    expect(run.exitCode, 0, reason: '${run.stderr}');
    final file = const ScenarioCodec(
      ProtocolCodec(),
    ).decodeFile(jsonDecode('${run.stdout}'))!;
    expect(file.aiVersion, 'v9.1');
    expect(file.scenarios, isNotEmpty);
    expect(
      file.scenarios.map((s) => s.betterPoints - s.aiPoints),
      everyElement(greaterThanOrEqualTo(10)),
    );
  });

  test(
    'bin/scenarios.dart explains how to use it when asked wrongly',
    () async {
      // When
      final run = await Process.run('dart', ['run', 'bin/scenarios.dart', 'x']);

      // Then
      expect(run.exitCode, 64);
      expect('${run.stderr}', contains('Usage: scenarios'));
    },
  );
}
