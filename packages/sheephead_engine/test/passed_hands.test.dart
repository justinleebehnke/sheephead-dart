import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';
import 'support/table.dart';
import 'support/stacked_shuffler.dart';

void main() {
  Table table({GameConfig? config}) =>
      Table.dealt([strongSeatOneDeal], config: config);

  /// Seats 1 and 2 pass, seat 3 picks; nobody steals.
  Table seatThreePicks() {
    final t = table();
    t.pass(1);
    t.pass(2);
    t.pick(3);
    t.bury(3, cards('AH AD'));
    t.declineAllSteals();
    return t;
  }

  test('nothing is remembered before the first hand is over', () {
    // Given
    final t = seatThreePicks();

    // When
    for (var i = 0; i < 5; i++) {
      t.playOneTrick();
    }

    // Then
    expect(t.view(0).passedHands, isEmpty);
  });

  test('a finished hand shows what each passer passed, and from which seat, '
      'to everyone', () {
    // Given
    final t = seatThreePicks();

    // When
    t.playOutHand();

    // Then
    for (var viewer = 0; viewer < 4; viewer++) {
      expect(
        t.view(viewer).passedHands.map((p) => (p.playerId.value, p.seat)),
        [(1, 0), (2, 1)],
      );
      expect(t.view(viewer).passedHands.map((p) => p.cards.toSet()), [
        cards('QC 7D QS QH AC AS').toSet(),
        cards('JD QD JC 10C 10S 10H').toSet(),
      ]);
    }
  });

  test('a player who never had to choose has passed nothing', () {
    // Given
    final t = table();

    // When: seat 1 picks at once.
    t.playWholeHand();

    // Then
    expect(t.view(0).passedHands, isEmpty);
  });

  test('passed hands add up over the game', () {
    // Given
    final t = seatThreePicks();
    t.playOutHand();

    // When: seat 1 deals the next hand; seat 2 passes and seat 3 picks.
    t.pass(2);
    t.pick(3);
    t.bury(3, cards('AH AD'));
    t.declineAllSteals();
    t.playOutHand();

    // Then
    expect(t.view(0).passedHands.map((p) => (p.playerId.value, p.seat)), [
      (1, 0),
      (2, 1),
      (2, 0),
    ]);
  });

  test('a passed-out hand is counted, and its cards stay hidden', () {
    // Given
    final t = table();

    // When
    t.everyonePasses();

    // Then
    expect(t.view(0).passOuts, 1);
    expect(t.view(0).passedHands, isEmpty);
  });

  test('a hand scrapped and redealt counts as passed out too', () {
    // Given
    final t = table(config: GameConfig.spitzer4(allPass: AllPassRule.redeal));

    // When
    t.everyonePasses();
    t.everyonePasses();

    // Then
    expect(t.view(2).passOuts, 2);
  });

  test('a Leaster is a passed-out hand whose four hands are then seen', () {
    // Given
    final t = table(config: GameConfig.spitzer4(allPass: AllPassRule.leaster));

    // When
    t.everyonePasses();
    t.playOutHand();

    // Then
    expect(t.view(0).passOuts, 1);
    expect(t.view(0).passedHands.map((p) => p.seat), [0, 1, 2, 3]);
  });
}
