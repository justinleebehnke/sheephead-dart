import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  Future<void> playOneHand(Table table) async {
    final picker = await table.playerToAct<PickPhaseViewDto>();
    await picker.picks();
    final hand = picker.latestView!.hand;
    await picker.buries(
      [
        for (final card in hand.skip(6)) game().codec.encodeCard(card),
      ].join(' '),
    );
    await table.everyoneDeclinesTheSteal();
    await table.playOutTheHand();
  }

  test('by default a passed-out last hand ends the game', () async {
    final table = await game().createTable(rounds: 1, seed: 7);
    final [alice, ..._] = await table.seatFourPlayers();
    for (var hand = 0; hand < 3; hand++) {
      await playOneHand(table);
    }
    await table.everyonePasses();

    await alice.sees(
      (v) => v.phase is GameResultPhaseViewDto,
      what: 'the final standings',
    );
  });

  test('a table set to play out doubles redeals a passed-out last hand '
      'as doubles', () async {
    final table = await game().createTable(
      rounds: 1,
      seed: 7,
      gameEnd: GameEndRule.playOutDoubles,
    );
    final [alice, ..._] = await table.seatFourPlayers();
    for (var hand = 0; hand < 3; hand++) {
      await playOneHand(table);
    }
    await table.everyonePasses();

    final redeal = await alice.sees(
      (v) => v.phase is PickPhaseViewDto && v.isDoublesHand,
      what: 'the doubles redeal',
    );
    expect(redeal.isDoublesHand, isTrue);
  });

  test('a scrap-and-redeal table redeals a passed-out hand without '
      'doubles', () async {
    final table = await game().createTable(
      deal: stackedDeal,
      allPass: AllPassRule.redeal,
      // The redeal is shuffled at random, and a K♦ cut card would rightly
      // start a round of doubles (1 deal in 26): rule that out, so only the
      // all-pass rule is under test.
      cutDoubles: false,
    );
    final [alice, ..._] = await table.seatFourPlayers();
    await table.everyonePasses();

    final passOut = await alice.sees(
      (v) => v.phase is AllPassPhaseViewDto,
      what: 'the pass-out',
    );
    expect((passOut.phase as AllPassPhaseViewDto).isRedealDoubles, isFalse);
    final redeal = await alice.isShown(
      (v) => v.phase is PickPhaseViewDto,
      what: 'the redeal',
    );
    expect(redeal.isDoublesHand, isFalse);
    expect(redeal.isIDealer, isTrue);
  });

  test('a table can switch off the K♦ cut round of doubles', () async {
    final table = await game().createTable(
      deal:
          '9C KC 9S KS 9H KD '
          'QC 7D QS QH AC AS '
          'JD QD JC 10C 10S 10H '
          'JS JH AD 10D KH AH '
          '9D 8D',
      cutDoubles: false,
    );
    final [alice, ..._] = await table.seatFourPlayers();

    expect(alice.latestView!.isCutCardDoubles, isFalse);
    expect(alice.latestView!.isDoublesHand, isFalse);
  });
}
