import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('at a five-seat table the dealer sits out and watches the hand face '
      'up', () async {
    final table = await game().createTable(deal: stackedDeal, seats: 5);
    final players = await table.seatPlayers(5);
    final [alice, bob, ..._] = players;

    final watching = await alice.sees(
      (v) => v.isISittingOut,
      what: 'Alice sitting out her deal',
    );
    expect(watching.revealed, isNotNull);
    expect(watching.isMyTurnToAct, isFalse);
    expect(bob.isToAct, isTrue);
    for (final player in players.skip(1)) {
      expect(player.latestView!.sittingOutId?.value, 0);
      expect(player.latestView!.hand, hasLength(6));
      expect(player.latestView!.revealed, isNull);
    }
  });

  test('a five-seat table seats five, and no more', () async {
    final table = await game().createTable(seats: 5);
    await table.seatPlayers(5);

    expect(table.join('Frank'), throwsStateError);
  });

  test('after a hand the deal passes left, and the new dealer sits', () async {
    final table = await game().createTable(deal: stackedDeal, seats: 5);
    final [alice, bob, ..._] = await table.seatPlayers(5);

    await table.passUntil(bob);
    await bob.picks();
    await bob.buries(
      [
        for (final card in bob.latestView!.hand.skip(6))
          game().codec.encodeCard(card),
      ].join(' '),
    );
    await table.everyoneDeclinesTheSteal();
    await table.playOutTheHand();

    await bob.sees((v) => v.isISittingOut, what: 'Bob sitting out his deal');
    final result = alice.views
        .map((v) => v.phase)
        .whereType<HandResultPhaseViewDto>()
        .first;
    expect(
      result.results.firstWhere((r) => r.id.value == 0).handPoints,
      0,
      reason: 'the sitting dealer neither wins nor pays',
    );
  });
}
