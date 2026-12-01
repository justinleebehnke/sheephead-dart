import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  Future<HandResultPhaseViewDto> handResultFor(Player player) async {
    final view = await player.sees(
      (v) => v.phase is HandResultPhaseViewDto,
      what: 'the hand result',
    );
    return view.phase as HandResultPhaseViewDto;
  }

  test('a 2v2 win with 91 or more pays two from each defender', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, carol, dave] = await table.seatFourPlayers();

    await bob.picks();
    await bob.buries('AC AS');
    await table.everyoneDeclinesTheSteal();
    await table.playOutTheHand();

    for (final player in [alice, bob, carol, dave]) {
      final result = await handResultFor(player);
      expect(result.pickingSideCardPoints, 102);
      expect(result.results.map((r) => r.handPoints), [-2, 2, 2, -2]);
    }
  });

  test('a lone picker swept without a trick pays the sweep and the '
      'no-trick penalty', () async {
    // Bob secretly holds the J♦, so he plays alone; Alice and Carol hold
    // every high trump between them, so Bob never takes a trick.
    final table = await game().createTable(
      deal:
          'QC 7D QS QH QD JC '
          'JD 9C 9S 9H KC KS '
          'JS JH AD 10D KD 8D '
          'AC 10C AS 10S AH 10H '
          'KH 9D',
    );
    final [alice, bob, carol, dave] = await table.seatFourPlayers();

    await bob.picks();
    await bob.buries('9C 9S');
    await table.everyoneDeclinesTheSteal();
    await table.playOutTheHand();

    for (final player in [alice, bob, carol, dave]) {
      final result = await handResultFor(player);
      expect(result.isNoTrickPenalty, isTrue);
      // Sweep loss alone: 18 to each defender; penalty: 4 to each.
      expect(result.results.map((r) => r.handPoints), [22, -66, 22, 22]);
    }
  });

  test('a K♦ cut makes this hand the first of a round of doubles', () async {
    // As the stacked deal, but the dealer's last card — the cut — is K♦.
    final table = await game().createTable(
      deal:
          '9C KC 9S KS 9H KD '
          'QC 7D QS QH AC AS '
          'JD QD JC 10C 10S 10H '
          'JS JH AD 10D KH AH '
          '9D 8D',
    );
    final players = await table.seatFourPlayers();

    for (final player in players) {
      final view = player.latestView!;
      expect(view.isCutCardDoubles, isTrue);
      expect(view.isDoublesHand, isTrue);
      expect(view.queuedDoublesHands, 3);
    }
  });

  test('an ordinary cut is not a doubles hand', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, _, _, _] = await table.seatFourPlayers();

    expect(alice.latestView!.isCutCardDoubles, isFalse);
    expect(alice.latestView!.isDoublesHand, isFalse);
    expect(alice.latestView!.queuedDoublesHands, 0);
  });
}
