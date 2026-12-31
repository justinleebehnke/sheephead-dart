import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

/// Every hand of a game against the AI, reviewed.
List<HandReviewDto> _reviews() {
  const engines = EngineFactory();
  const ais = AiFactory();
  final config = GameConfig.spitzer4(roundsPerGame: 2);
  final session = RecordingSession(
    engines.createSession(config, engines.createShuffler(5)),
  );
  final players = [
    for (var i = 0; i < 4; i++)
      ais.createPlayer(
        session,
        PlayerId(i),
        ais.createAi(AiKind.rules, config, seed: i),
      ),
  ];
  players.forEach(session.addObserver);
  for (final p in players) {
    p.onChanged();
  }
  final reviewer = const HandReviewerFactory(ais).create(config);
  return [for (final h in session.finishedHands) reviewer.review(h)];
}

void main() {
  const codec = HandReviewCodec(ProtocolCodec());

  test('a reviewed hand survives the wire', () {
    for (final review in _reviews()) {
      // When
      final wire = jsonEncode(codec.encode(review));
      final read = codec.decode(jsonDecode(wire))!;

      // Then
      expect(jsonEncode(codec.encode(read)), wire);
      expect(read.steps, hasLength(review.steps.length));
      final move = review.steps[1].move;
      expect(read.steps[1].move.runtimeType, move.runtimeType);
      expect(read.steps.last.results, review.steps.last.results);
    }
  });

  test('anything else is not a reviewed hand', () {
    for (final json in <Object?>[
      null,
      'hand',
      <String, Object?>{},
      {'steps': <Object?>[]},
      {
        'steps': [
          {'hands': 3},
        ],
      },
    ]) {
      expect(codec.decode(json), isNull);
    }
  });
}
