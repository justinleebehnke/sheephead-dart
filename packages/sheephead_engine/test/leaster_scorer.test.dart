import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/leaster_scorer.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/seat_order.dart';
import 'package:test/test.dart';

CompletedTrick trick(int winner, int points) =>
    CompletedTrick(plays: const [], winnerIndex: winner, points: points);

void main() {
  final scorer = LeasterScorer(
    GameConfig.spitzer4(),
    SeatOrder(GameConfig.spitzer4()),
  );

  MasterGameState leaster(
    List<CompletedTrick> tricks, {
    bool isDoublesHand = false,
  }) => MasterGameState(
    isLeaster: true,
    isDoublesHand: isDoublesHand,
    completedTricks: tricks,
  );

  test('the fewest points wins, one from each other player', () {
    // Given
    final state = leaster([
      trick(0, 30),
      trick(1, 10),
      trick(2, 40),
      trick(3, 40),
    ]);

    // When
    final outcome = scorer.score(state);

    // Then
    expect(outcome.winnerIndex, 1);
    expect(outcome.points, [-1, 3, -1, -1]);
  });

  test('each player\'s tricks are added up', () {
    // Given: seat 0's two tricks of 20 make 40, more than seat 1's 30.
    final state = leaster([
      trick(0, 20),
      trick(0, 20),
      trick(1, 30),
      trick(2, 35),
      trick(3, 35),
    ]);

    // When
    final outcome = scorer.score(state);

    // Then
    expect(outcome.winnerIndex, 1);
  });

  test('by default a player without a trick cannot win', () {
    // Given: seat 3 takes nothing.
    final state = leaster([trick(0, 30), trick(1, 50), trick(2, 40)]);

    // When
    final outcome = scorer.score(state);

    // Then
    expect(outcome.winnerIndex, 0);
    expect(outcome.points, [3, -1, -1, -1]);
  });

  test('a table can let a player without a trick win', () {
    // Given
    final lenient = LeasterScorer(
      GameConfig.spitzer4(isLeasterTricklessWinAllowed: true),
      SeatOrder(GameConfig.spitzer4()),
    );
    final state = leaster([trick(0, 30), trick(1, 50), trick(2, 40)]);

    // When
    final outcome = lenient.score(state);

    // Then
    expect(outcome.winnerIndex, 3);
    expect(outcome.points, [-1, -1, -1, 3]);
  });

  test('a tie for fewest pays nothing', () {
    // Given
    final state = leaster([
      trick(0, 20),
      trick(1, 20),
      trick(2, 40),
      trick(3, 40),
    ]);

    // When
    final outcome = scorer.score(state);

    // Then
    expect(outcome.winnerIndex, isNull);
    expect(outcome.points, [0, 0, 0, 0]);
  });

  test('a doubles hand pays double', () {
    // Given
    final state = leaster([
      trick(0, 30),
      trick(1, 10),
      trick(2, 40),
      trick(3, 40),
    ], isDoublesHand: true);

    // When
    final outcome = scorer.score(state);

    // Then
    expect(outcome.points, [-2, 6, -2, -2]);
  });
}
