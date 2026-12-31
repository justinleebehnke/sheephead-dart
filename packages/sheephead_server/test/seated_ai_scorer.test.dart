import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

void main() {
  test('the rules AI scores what its replayed hand scores', () {
    // Given
    const seated = SeatedAiScorer(EngineFactory(), AiFactory(), AiKind.rules);
    const replayed = ReplayAiScorer(
      EngineHandReplayer(EngineFactory(), AiFactory()),
    );

    // Then
    expect(
      [for (var i = 0; i < 8; i++) seated.aiPoints(77 + i, i % 4)],
      [for (var i = 0; i < 8; i++) replayed.aiPoints(77 + i, i % 4)],
    );
  });

  test('another kind of AI plays its own way', () {
    // Given
    const rules = SeatedAiScorer(EngineFactory(), AiFactory(), AiKind.rules);
    const random = SeatedAiScorer(EngineFactory(), AiFactory(), AiKind.random);

    // Then
    expect([
      for (var i = 0; i < 8; i++) random.aiPoints(77 + i, i % 4),
    ], isNot([for (var i = 0; i < 8; i++) rules.aiPoints(77 + i, i % 4)]));
  });
}
