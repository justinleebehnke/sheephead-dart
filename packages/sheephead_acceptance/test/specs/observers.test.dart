import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('an observer sees every hand and the blind, and every player is told '
      'they are watching', () async {
    final table = await game().createTable(
      deal: stackedDeal,
      allowObservers: true,
    );
    final players = await table.seatFourPlayers();

    final janice = await table.observe('Janice');

    final view = await janice.sees(
      (v) => v.revealed != null,
      what: 'the table face up',
    );
    final revealed = view.revealed!;
    expect(revealed.hands.map((h) => h.cards.length), [6, 6, 6, 6]);
    expect(revealed.hands[1].cards.first.label, 'Q♣');
    expect(revealed.blind.map((c) => c.label), ['9♦', '8♦']);
    for (final player in players) {
      await player.seesObservers(
        (names) => names.contains('Janice'),
        what: 'Janice observing',
      );
      expect(player.latestView!.revealed, isNull);
    }
  });

  test(
    'an observer follows the game as it is played, and sees the bury',
    () async {
      final table = await game().createTable(
        deal: stackedDeal,
        allowObservers: true,
      );
      final [_, bob, _, _] = await table.seatFourPlayers();
      final janice = await table.observe('Janice');

      await table.passUntil(bob);
      await bob.picks();
      await bob.buries('AC AS');

      await janice.sees(
        (v) => v.revealed!.buried.map((c) => c.label).join(' ') == 'A♣ A♠',
        what: 'the bury',
      );
    },
  );

  test('an observer cannot play', () async {
    final table = await game().createTable(
      deal: stackedDeal,
      allowObservers: true,
    );
    await table.seatFourPlayers();
    final janice = await table.observe('Janice');

    expect(await janice.passes(), isA<Rejected>());
  });

  test('a player is told when an observer leaves', () async {
    final table = await game().createTable(allowObservers: true);
    final [alice, ..._] = await table.seatFourPlayers();
    final janice = await table.observe('Janice');
    await alice.seesObservers((names) => names.isNotEmpty);

    await janice.dropsConnection();

    await alice.seesObservers(
      (names) => names.isEmpty,
      what: 'nobody observing',
    );
  });

  test('a table does not allow observers unless it is set to', () async {
    final table = await game().createTable();

    expect(table.observe('Janice'), throwsStateError);
  });
}
