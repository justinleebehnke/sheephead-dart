import 'package:sheephead_sim/sheephead_sim.dart';
import 'package:test/test.dart';

/// The rules AI scores +3, the strongest +5, and novices 1, 2, 3, … in
/// turn.
class _FakeHand implements IHandPlayer {
  var _novices = 0;

  @override
  int playAi(int seed, int seat) => 3;

  @override
  int playStrong(int seed, int seat) => 5;

  @override
  int playNovice(int seed, int seat, int run) => ++_novices;
}

void main() {
  test('reports the rules AI, the strongest, and the novices\' average', () {
    // Given
    final oracle = HandOracle(_FakeHand(), noviceRuns: 3);

    // When
    final analysis = oracle.analyse(7, 2);

    // Then
    expect([analysis.ai, analysis.strong, analysis.novice], [3, 5, 2.0]);
  });

  test('the novices\' spread is their standard deviation', () {
    // Given: novices score 1, 2, 3
    final oracle = HandOracle(_FakeHand(), noviceRuns: 3);

    // When
    final analysis = oracle.analyse(7, 2);

    // Then
    expect(analysis.noviceSpread, closeTo(0.8165, 0.0001));
  });

  test('the best is the highest score any player reached', () {
    // Given: novices score 1 to 9, above both AIs
    final oracle = HandOracle(_FakeHand(), noviceRuns: 9);

    // When
    final analysis = oracle.analyse(7, 2);

    // Then
    expect(analysis.best, 9);
  });
}
