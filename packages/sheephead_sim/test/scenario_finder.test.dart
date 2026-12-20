import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_sim/sheephead_sim.dart';
import 'package:test/test.dart';

const _me = PlayerId(1);
const _pick = PickCommandDto(_me);
const _pass = PassCommandDto(_me);
const _nine = PlayCardCommandDto(
  playerId: _me,
  card: Card(Suit.diamonds, Rank.nine),
);
const _queen = PlayCardCommandDto(
  playerId: _me,
  card: Card(Suit.spades, Rank.queen),
);

/// The AI passes, then plays the 9♦ (it could pick, or play the Q♠), and
/// scores [_aiPoints]. A line that leaves the AI's at one decision scores
/// what [swaps] says for that choice.
class _FakeReplayer implements IHandReplayer {
  _FakeReplayer(this.swaps);

  final Map<CommandDto, int> swaps;
  static const _aiPoints = -3;
  static const _ai = [_pass, _nine];
  static const _options = [
    [_pick, _pass],
    [_nine, _queen],
  ];
  final calls = <(List<CommandDto>, int?)>[];

  @override
  HandReplayDto replay(
    GameConfig config,
    int seed,
    int seat,
    List<CommandDto> moves, {
    int? switchAt,
    int? onlyAt,
  }) {
    calls.add((moves, switchAt));
    final changed = moves.isEmpty ? null : moves.last;
    return HandReplayDto(
      points: swaps[changed] ?? _aiPoints,
      decisions: [
        for (var i = 0; i < _ai.length; i++)
          ReplayedDecisionDto(
            played: i == moves.length - 1 ? changed! : _ai[i],
            aiChoice: _ai[i],
            isAsAi: i != moves.length - 1 || changed == _ai[i],
            summary: '',
            reasons: const [],
            options: _options[i],
          ),
      ],
    );
  }
}

void main() {
  final config = GameConfig.daily();

  test('a hand where no single change gains enough is no scenario', () {
    // Given: playing the Q♠ gains only 6
    final finder = ScenarioFinder(_FakeReplayer({_queen: 3}), config);

    // When
    final found = finder.find(5);

    // Then
    expect(found, isNull);
  });

  test('a change that gains 10 or more is a scenario: the seat, the '
      'decision, the AI\'s choice, the better one and both scores', () {
    // Given: playing the Q♠ instead of the 9♦ gains 12
    final finder = ScenarioFinder(_FakeReplayer({_queen: 9}), config);

    // When: seed 5 is played from seat 5 % 4 = 1
    final found = finder.find(5)!;

    // Then
    expect((found.seed, found.seat, found.decision), (5, 1, 1));
    expect(found.aiChoice, _nine);
    expect(found.better, _queen);
    expect((found.aiPoints, found.betterPoints), (-3, 9));
  });

  test('of several, the change that gains most is the scenario', () {
    // Given: picking gains 15, the Q♠ 12
    final finder = ScenarioFinder(
      _FakeReplayer({_pick: 12, _queen: 9}),
      config,
    );

    // When
    final found = finder.find(5)!;

    // Then
    expect(found.better, _pick);
    expect(found.decision, 0);
  });

  test('only the one decision changes: the AI\'s own moves before it, the '
      'AI\'s after', () {
    // Given
    final replayer = _FakeReplayer({});
    final finder = ScenarioFinder(replayer, config);

    // When
    finder.find(5);

    // Then
    expect(
      replayer.calls,
      contains(
        isA<(List<CommandDto>, int?)>()
            .having((c) => c.$1, 'moves', [_pass, _queen])
            .having((c) => c.$2, 'switchAt', 2),
      ),
    );
  });
}
