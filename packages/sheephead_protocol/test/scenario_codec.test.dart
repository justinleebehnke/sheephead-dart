import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

void main() {
  const codec = ScenarioCodec(ProtocolCodec());
  const seat = PlayerId(2);
  const file = ScenarioFileDto(
    aiVersion: 'v9',
    scenarios: [
      ScenarioDto(
        seed: 42,
        seat: 2,
        decision: 3,
        aiChoice: PlayCardCommandDto(
          playerId: seat,
          card: Card(Suit.diamonds, Rank.nine),
        ),
        better: PlayCardCommandDto(
          playerId: seat,
          card: Card(Suit.spades, Rank.queen),
        ),
        aiPoints: -9,
        betterPoints: 9,
        lookAhead: LookAheadVerdict.mistake,
      ),
    ],
  );

  test('a scenario file survives being written and read back', () {
    // Given
    final written = jsonEncode(codec.encodeFile(file));

    // When
    final read = codec.decodeFile(jsonDecode(written))!;

    // Then
    final s = read.scenarios.single;
    expect(read.aiVersion, 'v9');
    expect((s.seed, s.seat, s.decision), (42, 2, 3));
    expect((s.aiPoints, s.betterPoints), (-9, 9));
    expect((s.aiChoice as PlayCardCommandDto).card.rank, Rank.nine);
    expect((s.better as PlayCardCommandDto).card.suit, Suit.spades);
    expect((s.better as PlayCardCommandDto).playerId, seat);
    expect(s.lookAhead, LookAheadVerdict.mistake);
  });

  test('a scenario look-ahead has not judged reads back unjudged', () {
    // Given
    final json = codec.encodeFile(file);
    final scenarios = json['scenarios']! as List;
    (scenarios.single as Map).remove('lookAhead');

    // When
    final read = codec.decodeFile(json)!;

    // Then
    expect(read.scenarios.single.lookAhead, isNull);
  });

  test('a file that is not a scenario file reads as nothing', () {
    // Then
    expect(codec.decodeFile('nope'), isNull);
    expect(codec.decodeFile({'aiVersion': 'v9', 'scenarios': 3}), isNull);
    expect(
      codec.decodeFile({
        'aiVersion': 'v9',
        'scenarios': [
          {'seed': 1},
        ],
      }),
      isNull,
    );
  });
}
