@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

void main() {
  test('bin/daily.dart writes a day file with a hand for each seat', () async {
    // When
    final run = await Process.run('dart', [
      'run',
      'bin/daily.dart',
      '2026-12-04',
      '2',
      '4',
    ]);

    // Then
    expect(run.exitCode, 0, reason: '${run.stderr}');
    final day = const DailyDayCodec().decodeDay(jsonDecode('${run.stdout}'))!;
    expect(day.date, '2026-12-04');
    expect(day.hands.map((h) => h.seat), [0, 1, 2, 3]);
    expect(day.hands.map((h) => h.seed).toSet(), {2, 3, 4, 5});
  });

  test('bin/daily.dart explains how to use it when asked wrongly', () async {
    // When
    final run = await Process.run('dart', ['run', 'bin/daily.dart', 'x']);

    // Then
    expect(run.exitCode, 64);
    expect('${run.stderr}', contains('Usage: daily'));
  });
}
