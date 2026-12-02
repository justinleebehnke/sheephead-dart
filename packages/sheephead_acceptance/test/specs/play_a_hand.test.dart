import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('four players play a hand to its result over the API', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, carol, dave] = await table.seatFourPlayers();

    await table.passUntil(bob);
    expect(await bob.picks(), isA<Accepted>());
    expect(await bob.buries('AC AS'), isA<Accepted>());
    await table.everyoneDeclinesTheSteal();
    await table.playOutTheHand();

    for (final player in [alice, bob, carol, dave]) {
      final result = await player.sees(
        (v) => v.phase is HandResultPhaseViewDto,
        what: 'the hand result',
      );
      final phase = result.phase as HandResultPhaseViewDto;
      expect(phase.results.map((r) => r.handPoints), [-2, 2, 2, -2]);
      expect(phase.pickingSideCardPoints, 102);
    }
  });

  test('each player is dealt their stated cards', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, _, _] = await table.seatFourPlayers();

    expect(alice.latestView!.hand.map((c) => c.label), [
      'K♣', '9♣', 'K♠', '9♠', 'K♥', '9♥', // in display order
    ]);
    expect(bob.latestView!.hand.first.label, 'Q♣');
  });

  test('the player left of the dealer is first to act', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, carol, dave] = await table.seatFourPlayers();

    expect(bob.isToAct, isTrue);
    expect([alice, carol, dave].any((p) => p.isToAct), isFalse);
    expect(alice.latestView!.isIDealer, isTrue);
  });

  test(
    'a stolen blind is announced to everyone before the first lead',
    () async {
      final table = await game().createTable(deal: stackedDeal);
      final [alice, bob, carol, dave] = await table.seatFourPlayers();

      await bob.picks();
      await bob.buries('AC AS');
      await carol.declinesTheSteal();
      await dave.stealsTheBlind();

      for (final player in [alice, bob, carol]) {
        final view = await player.sees(
          (v) => v.opponents.any((o) => o.id.value == 3 && o.isStealer),
          what: 'Dave steal the blind',
        );
        expect(view.phase, isA<TrickPlayPhaseViewDto>());
        expect((view.phase as TrickPlayPhaseViewDto).trick, isEmpty);
      }
      expect(dave.latestView!.isIStealer, isTrue);
    },
  );

  test('an announced J♦ bury blocks the steal, like a chop', () async {
    final table = await game().createTable(
      deal:
          '9C KC 9S KS 9H KH '
          'QC 7D QS QH AC AS '
          '9D QD JC 10C 10S 10H '
          'JS JH AD 10D KD AH '
          'JD 8D',
    );
    final [alice, bob, carol, _] = await table.seatFourPlayers();

    await bob.picks();
    await bob.buries('JD 8D', goingAlone: true);

    await carol.isShown(
      (v) => v.phase is TrickPlayPhaseViewDto,
      what: 'trick play, with no steal offer',
    );
    final seen = alice.latestView!.opponents.firstWhere((o) => o.id.value == 1);
    expect(seen.isPartnerCardBuried, isTrue);
  });

  test('a game of one round ends with final standings for everyone', () async {
    final table = await game().createTable(rounds: 1, seed: 7);
    final players = await table.seatFourPlayers();

    for (var hand = 0; hand < 4; hand++) {
      final picker = await table.playerToAct<PickPhaseViewDto>();
      await picker.picks();
      await picker.buries(picker.latestView!.hand.skip(6).map(_code).join(' '));
      await table.everyoneDeclinesTheSteal();
      await table.playOutTheHand();
    }

    for (final player in players) {
      final end = await player.sees(
        (v) => v.phase is GameResultPhaseViewDto,
        what: 'the final standings',
      );
      final standings = (end.phase as GameResultPhaseViewDto).standings;
      expect(standings.fold<int>(0, (sum, s) => sum + s.runningTotal), 0);
    }
  });
}

String _code(Card card) => card.label
    .replaceAll('♣', 'C')
    .replaceAll('♦', 'D')
    .replaceAll('♥', 'H')
    .replaceAll('♠', 'S');
