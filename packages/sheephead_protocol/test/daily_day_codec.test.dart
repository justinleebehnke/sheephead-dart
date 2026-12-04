import 'dart:convert';

import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

void main() {
  const codec = DailyDayCodec();

  const day = DailyDayDto(
    date: '2026-12-04',
    aiVersion: 'v9',
    hands: [
      DailyHandDto(seed: 20, seat: 0, best: 18, ai: 9, novice: -13.6),
      DailyHandDto(seed: 92, seat: 1, best: 18, ai: 18, novice: -4.25),
    ],
  );

  test('a day survives being written to a file and read back', () {
    // Given
    final file = jsonEncode(codec.encodeDay(day));

    // When
    final read = codec.decodeDay(jsonDecode(file))!;

    // Then
    expect(read.date, '2026-12-04');
    expect(read.aiVersion, 'v9');
    expect(read.hands.map((h) => h.seed), [20, 92]);
    expect(read.hands.map((h) => h.seat), [0, 1]);
    expect(read.hands.map((h) => h.best), [18, 18]);
    expect(read.hands.map((h) => h.ai), [9, 18]);
    expect(read.hands.map((h) => h.novice), [-13.6, -4.25]);
  });

  test('a whole-number novice score reads back as a number', () {
    // Given
    final json = codec.encodeDay(day)
      ..['hands'] = [
        {'seed': 1, 'seat': 2, 'best': 3, 'ai': 0, 'novice': -7},
      ];

    // When
    final read = codec.decodeDay(json)!;

    // Then
    expect(read.hands.single.novice, -7.0);
  });

  test('a file that is not a day reads as nothing', () {
    // Then
    expect(codec.decodeDay('nope'), isNull);
    expect(codec.decodeDay({'date': '2026-12-04'}), isNull);
    expect(
      codec.decodeDay({
        'date': '2026-12-04',
        'aiVersion': 'v9',
        'hands': [
          {'seed': 'x'},
        ],
      }),
      isNull,
    );
  });
}
