import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/hand_scorer.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/seat_order.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

/// A trick worth [points] taken by [winner]. Only the winner and the points
/// matter to the scorer.
CompletedTrick trick(int winner, int points) =>
    CompletedTrick(plays: const [], winnerIndex: winner, points: points);

void main() {
  const evaluator = TrumpEvaluator(TrumpOrders.spitzer);
  final scorer = HandScorer(
    GameConfig.spitzer4(),
    evaluator,
    SeatOrder(GameConfig.spitzer4()),
    HandSettlement(GameConfig.spitzer4(), evaluator),
  );

  group('a 2v2 hand pays picker and partner the same', () {
    MasterGameState twoVsTwo(List<CompletedTrick> tricks) => MasterGameState(
      pickerIndex: 1,
      partnerIndex: 2,
      completedTricks: tricks,
    );

    test('every trick taken pays three', () {
      final outcome = scorer.score(twoVsTwo([trick(1, 100), trick(2, 20)]));

      expect(outcome.points, [-3, 3, 3, -3]);
    });

    test('91 or more pays two', () {
      final outcome = scorer.score(
        twoVsTwo([trick(1, 71), trick(2, 20), trick(0, 29)]),
      );

      expect(outcome.points, [-2, 2, 2, -2]);
    });

    test('61 to 90 pays one', () {
      final outcome = scorer.score(
        twoVsTwo([trick(1, 50), trick(2, 40), trick(0, 30)]),
      );

      expect(outcome.points, [-1, 1, 1, -1]);
    });

    test('31 to 60 loses two', () {
      final outcome = scorer.score(
        twoVsTwo([trick(1, 31), trick(2, 29), trick(0, 60)]),
      );

      expect(outcome.points, [2, -2, -2, 2]);
    });

    test('30 or fewer loses four', () {
      final outcome = scorer.score(
        twoVsTwo([trick(1, 10), trick(2, 20), trick(0, 90)]),
      );

      expect(outcome.points, [4, -4, -4, 4]);
    });

    test('taking no trick loses six', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          buriedCards: cards('AC 10C'),
          completedTricks: [trick(0, 50), trick(3, 49)],
        ),
      );

      expect(outcome.points, [6 + 4, -6 - 12, -6 + 4, 6 + 4]);
    });

    test('a zero-point trick breaks the sweep', () {
      final outcome = scorer.score(twoVsTwo([trick(1, 120), trick(3, 0)]));

      expect(outcome.points, [-2, 2, 2, -2]);
      expect(outcome.pickingSideTricks, TricksTaken.some);
    });

    test('every trick taken is told as all the tricks', () {
      final outcome = scorer.score(twoVsTwo([trick(1, 100), trick(2, 20)]));

      expect(outcome.pickingSideTricks, TricksTaken.all);
    });

    test('no trick taken is told as no tricks', () {
      final outcome = scorer.score(twoVsTwo([trick(0, 100), trick(3, 20)]));

      expect(outcome.pickingSideTricks, TricksTaken.none);
    });

    test('the partner\'s tricks count for the picking side', () {
      final outcome = scorer.score(
        twoVsTwo([trick(1, 10), trick(2, 55), trick(0, 55)]),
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
      expect(outcome.isTiedHand, isTrue);
    });

    test('one point more than half is a win', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 0,
          completedTricks: [trick(0, 61), trick(1, 59)],
        ),
      );

      expect(outcome.points.first, isPositive);
      expect(outcome.isTiedHand, isFalse);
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

  group('going alone pays three times as much per defender', () {
    MasterGameState alone(List<CompletedTrick> tricks) => MasterGameState(
      pickerIndex: 3,
      isPickerGoingAlone: true,
      completedTricks: tricks,
    );

    test('a sweep collects 27', () {
      expect(scorer.score(alone([trick(3, 120)])).points, [-9, -9, -9, 27]);
    });

    test('91 or more collects 18', () {
      final outcome = scorer.score(alone([trick(3, 95), trick(0, 25)]));

      expect(outcome.points, [-6, -6, -6, 18]);
    });

    test('61 to 90 collects 9', () {
      final outcome = scorer.score(alone([trick(3, 80), trick(0, 40)]));

      expect(outcome.points, [-3, -3, -3, 9]);
    });

    test('31 to 60 loses 18', () {
      final outcome = scorer.score(alone([trick(3, 40), trick(0, 80)]));

      expect(outcome.points, [6, 6, 6, -18]);
    });

    test('30 or fewer loses 36', () {
      final outcome = scorer.score(alone([trick(3, 20), trick(0, 100)]));

      expect(outcome.points, [12, 12, 12, -36]);
    });

    test('taking no trick loses 54, plus the no-trick penalty', () {
      final outcome = scorer.score(alone([trick(0, 120)]));

      expect(outcome.points, [18 + 4, 18 + 4, 18 + 4, -54 - 12]);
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

      expect(outcome.points, [-3, -3, -3, 9]);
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
      expect(outcome.points, [-3, -3, -3, 9]);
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

      expect(outcome.points, [6, 6, -18, 6]);
    });

    test('a trickless original picker pays no penalty', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          stealerIndex: 3,
          completedTricks: [trick(3, 80), trick(0, 40)],
        ),
      );

      expect(outcome.points, [-3, -3, -3, 9]);
      expect(outcome.isNoTrickPenalty, isFalse);
    });

    test('a trickless stealer pays the penalty', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          stealerIndex: 3,
          completedTricks: [trick(1, 120)],
        ),
      );

      expect(outcome.points, [22, 22, 22, -66]);
      expect(outcome.isNoTrickPenalty, isTrue);
    });
  });

  group('doubles', () {
    test('a doubles hand pays the base payout twice', () {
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

    test('the no-trick penalty is not doubled', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          isPickerGoingAlone: true,
          isDoublesHand: true,
          completedTricks: [trick(0, 120)],
        ),
      );

      expect(outcome.points, [36 + 4, -108 - 12, 36 + 4, 36 + 4]);
    });
  });

  group('the no-trick penalty', () {
    test('a trickless picker pays it even when the partner wins', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          completedTricks: [trick(2, 80), trick(0, 40)],
        ),
      );

      expect(outcome.points, [-1 + 4, 1 - 12, 1 + 4, -1 + 4]);
      expect(outcome.isNoTrickPenalty, isTrue);
    });

    test('a picker who took a trick pays none', () {
      final outcome = scorer.score(
        MasterGameState(
          pickerIndex: 1,
          isPickerGoingAlone: true,
          completedTricks: [trick(1, 10), trick(0, 110)],
        ),
      );

      expect(outcome.points, [12, -36, 12, 12]);
      expect(outcome.isNoTrickPenalty, isFalse);
    });

    test('its size comes from the config', () {
      final lenient = HandScorer(
        GameConfig.spitzer4(noTrickPenalty: 1),
        evaluator,
        SeatOrder(GameConfig.spitzer4()),
        HandSettlement(GameConfig.spitzer4(noTrickPenalty: 1), evaluator),
      );

      final outcome = lenient.score(
        MasterGameState(
          pickerIndex: 1,
          partnerIndex: 2,
          completedTricks: [trick(2, 80), trick(0, 40)],
        ),
      );

      expect(outcome.points, [0, -2, 2, 0]);
    });
  });

  test('every settlement sums to zero', () {
    final outcomes = [
      scorer.score(
        MasterGameState(
          pickerIndex: 0,
          partnerIndex: 3,
          completedTricks: [trick(3, 120)],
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
