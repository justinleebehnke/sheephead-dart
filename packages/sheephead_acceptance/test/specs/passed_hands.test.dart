import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('once a hand is over, the table remembers what each player passed, '
      'as everyone saw them play it', () async {
    // Given: Bob passes the best hand at the table, and Carol picks.
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, carol, _] = await table.seatFourPlayers();
    await table.passUntil(carol);
    await carol.picks();
    await carol.buries('10S 10H');
    await table.everyoneDeclinesTheSteal();
    expect(alice.latestView!.passedHands, isEmpty, reason: 'still hidden');

    // When
    await table.playOutTheHand();

    // Then
    final view = await alice.sees(
      (v) => v.passedHands.isNotEmpty,
      what: 'the hand Bob passed',
    );
    final passed = view.passedHands.single;
    expect(passed.playerId, bob.latestView!.id);
    expect(passed.seat, 0);
    expect(passed.cards.map((c) => c.label).toSet(), {
      'Q♣',
      '7♦',
      'Q♠',
      'Q♥',
      'A♣',
      'A♠',
    });
  });

  test('the table remembers how many hands everyone passed, but not the '
      'cards, which nobody saw', () async {
    // Given
    final table = await game().createTable(deal: stackedDeal);
    final [alice, _, _, _] = await table.seatFourPlayers();

    // When
    await table.everyonePasses();

    // Then
    final view = await alice.sees(
      (v) => v.phase is PickPhaseViewDto && v.passOuts == 1,
      what: 'the redeal after a pass-out',
    );
    expect(view.passedHands, isEmpty);
  });
}
