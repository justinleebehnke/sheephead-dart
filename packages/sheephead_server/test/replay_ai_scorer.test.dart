import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeReplayer implements IHandReplayer {
  (int, int, List<CommandDto>, int?)? asked;
  GameConfig? config;

  @override
  HandReplayDto replay(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves, {
    int? switchAt,
    int? onlyAt,
  }) {
    this.config = config;
    asked = (seed, seat, moves, switchAt);
    return const HandReplayDto(points: -4, decisions: []);
  }
}

void main() {
  test('the AI\'s points are its replay of the hand, playing the seat from '
      'the first decision', () {
    // Given
    final replayer = _FakeReplayer();

    // When
    final points = ReplayAiScorer(replayer).aiPoints(77, 2);

    // Then
    expect(points, -4);
    expect(replayer.asked, (77, 2, const <CommandDto>[], 0));
  });

  test('the hand is replayed under the ranked (daily) rules', () {
    // Given
    final replayer = _FakeReplayer();

    // When
    ReplayAiScorer(replayer).aiPoints(77, 2);

    // Then
    final config = replayer.config!;
    expect(
      (config.handsPerGame, config.allPass, config.roundOfDoublesCutCard),
      (1, AllPassRule.redeal, null),
    );
  });
}
