import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('when everyone passes at a Leaster table, the same hand is played '
      'as a Leaster', () async {
    final table = await game().createTable(
      deal: stackedDeal,
      allPass: AllPassRule.leaster,
    );
    final players = await table.seatFourPlayers();
    final [alice, bob, _, _] = players;

    await table.everyonePasses();

    final view = await bob.isShown(
      (v) => v.isMyTurnToAct && v.phase is TrickPlayPhaseViewDto,
      what: 'the Leaster lead',
    );
    expect(view.isLeaster, isTrue);
    expect(view.hand.first.label, 'Q♣', reason: 'the same cards, no redeal');
    expect(alice.latestView!.isLeaster, isTrue);
  });

  test('the Leaster result names the winner, pays them one from each '
      'player, and shows the blind', () async {
    final table = await game().createTable(
      deal: stackedDeal,
      allPass: AllPassRule.leaster,
    );
    final players = await table.seatFourPlayers();
    await table.everyonePasses();
    await table.playOutTheHand();

    for (final player in players) {
      final view = await player.sees(
        (v) => v.phase is LeasterResultPhaseViewDto,
        what: 'the Leaster result',
      );
      final result = view.phase as LeasterResultPhaseViewDto;
      expect(result.blind.map((c) => c.label), ['9♦', '8♦']);
      final points = result.results.map((r) => r.handPoints).toList();
      final winner = result.winnerId;
      if (winner == null) {
        expect(points, [0, 0, 0, 0]);
      } else {
        expect(points[winner.value], 3);
        expect(points.where((p) => p == -1), hasLength(3));
      }
    }
  });

  test('a Leaster counts as one of the game\'s hands', () async {
    final table = await game().createTable(
      deal: stackedDeal,
      allPass: AllPassRule.leaster,
      rounds: 1,
    );
    final [alice, bob, _, _] = await table.seatFourPlayers();
    await table.everyonePasses();
    await table.playOutTheHand();

    // Bob deals the next hand: the Leaster used up Alice's deal.
    await bob.sees(
      (v) => v.isIDealer && v.phase is PickPhaseViewDto,
      what: 'his deal',
    );
    expect(alice.latestView!.isIDealer, isFalse);
  });
}
