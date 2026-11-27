import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/hand_scorer.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

/// A trick worth [points] taken by [winner]. Only the winner and the points
/// matter to the scorer.
CompletedTrick trick(int winner, int points) =>
    CompletedTrick(plays: const [], winnerIndex: winner, points: points);

void main() {
  const evaluator = TrumpEvaluator(TrumpOrders.spitzer);
  final scorer = HandScorer(GameConfig.spitzer4(), evaluator);

  group('picker with a partner', () {
    test('winning pays picker and partner one each from each defender', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          completedTricks: [trick(1, 40), trick(2, 30), trick(0, 50)],
        ),
      );

      expect(outcome.points, [-1, 1, 1, -1]);
    });

    test('losing costs picker and partner one each', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          completedTricks: [trick(1, 30), trick(2, 20), trick(0, 70)],
        ),
      );

      expect(outcome.points, [1, -1, -1, 1]);
    });

    test('the partner\'s tricks count for the picking side', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          completedTricks: [trick(1, 10), trick(2, 55), trick(0, 55)],
        ),
      );

      expect(outcome.pickingSideCardPoints, 65);
    });
  });

  group('the winning line', () {
    test('exactly half the points is a loss for the picker', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 0,
          completedTricks: [trick(0, 60), trick(1, 60)],
        ),
      );

      expect(outcome.points.first, isNegative);
    });

    test('one point more than half is a win', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 0,
          completedTricks: [trick(0, 61), trick(1, 59)],
        ),
      );

      expect(outcome.points.first, isPositive);
    });

    test('buried points count for the picker', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 0,
          buriedCards: cards('AC 10C'),
          completedTricks: [trick(0, 40), trick(1, 59)],
        ),
      );

      expect(outcome.pickingSideCardPoints, 61);
      expect(outcome.points.first, isPositive);
    });
  });

  group('going alone', () {
    test('a lone winner collects from all three defenders', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 3,
          isPickerGoingAlone: true,
          completedTricks: [trick(3, 80), trick(0, 40)],
        ),
      );

      expect(outcome.points, [-1, -1, -1, 3]);
    });

    test('a lone loser pays all three defenders', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 3,
          isPickerGoingAlone: true,
          completedTricks: [trick(3, 40), trick(0, 80)],
        ),
      );

      expect(outcome.points, [1, 1, 1, -3]);
    });
  });

  group('a stolen blind', () {
    test('the stealer plays alone against the picker too', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          stealerIndex: 3,
          completedTricks: [trick(3, 70), trick(1, 30), trick(2, 20)],
        ),
      );

      expect(outcome.points, [-1, -1, -1, 3]);
    });

    test('the bury counts for the stealer, not the picker', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          stealerIndex: 3,
          buriedCards: cards('AC AS'),
          completedTricks: [trick(3, 40), trick(1, 58)],
        ),
      );

      expect(outcome.pickingSideCardPoints, 62);
      expect(outcome.points, [-1, -1, -1, 3]);
    });

    test('the former partner\'s tricks do not help the stealer', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 3,
          stealerIndex: 2,
          completedTricks: [trick(2, 50), trick(3, 70)],
        ),
      );

      expect(outcome.points, [1, 1, -3, 1]);
    });
  });

  group('doubles', () {
    test('a doubles hand pays twice', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          isDoublesHand: true,
          completedTricks: [trick(1, 70), trick(0, 50)],
        ),
      );

      expect(outcome.points, [-2, 2, 2, -2]);
    });
  });

  group('picker takes no trick', () {
    final trickless = MasterGameState(
      pickerIndex: 1,
      isPickerGoingAlone: true,
      completedTricks: [trick(0, 70), trick(2, 50)],
    );

    test('the loss is multiplied by the configured penalty', () {
      final outcome = scorer.score(trickless);

      expect(outcome.points, [4, -12, 4, 4]);
      expect(outcome.isNoTrickPenalty, isTrue);
    });

    test('the multiplier comes from the config', () {
      final lenient = HandScorer(
        GameConfig.spitzer4(pickerNoTrickMultiplier: 2),
        evaluator,
      );

      expect(lenient.score(trickless).points, [2, -6, 2, 2]);
    });

    test('a multiplier of one switches the penalty off', () {
      final off = HandScorer(
        GameConfig.spitzer4(pickerNoTrickMultiplier: 1),
        evaluator,
      );

      expect(off.score(trickless).points, [1, -3, 1, 1]);
    });

    test('a doubles hand stacks with the penalty', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          isPickerGoingAlone: true,
          isDoublesHand: true,
          completedTricks: [trick(0, 120)],
        ),
      );

      expect(outcome.points, [8, -24, 8, 8]);
    });

    test('a picker who loses but took a trick is not penalised', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          isPickerGoingAlone: true,
          completedTricks: [trick(1, 10), trick(0, 110)],
        ),
      );

      expect(outcome.points, [1, -3, 1, 1]);
      expect(outcome.isNoTrickPenalty, isFalse);
    });

    test('a trickless picker carried to a win by the partner is not '
        'penalised', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          completedTricks: [trick(2, 80), trick(0, 40)],
        ),
      );

      expect(outcome.points, [-1, 1, 1, -1]);
      expect(outcome.isNoTrickPenalty, isFalse);
    });

    test('a trickless stealer is penalised like a picker', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          stealerIndex: 3,
          completedTricks: [trick(1, 120)],
        ),
      );

      expect(outcome.points, [4, 4, 4, -12]);
    });
  });

  test('every settlement sums to zero', () {
    final outcomes = [
      scorer.score(
        MasterGameState(
          pickerIndex: 0,
          partnerIndex: 3,
          completedTricks: [trick(0, 120)],
        ),
      ),
      scorer.score(
        MasterGameState(pickerIndex: 0, completedTricks: [trick(1, 120)]),
      ),
    ];

    for (final outcome in outcomes) {
      expect(outcome.points.reduce((a, b) => a + b), 0);
    }
  });
}
