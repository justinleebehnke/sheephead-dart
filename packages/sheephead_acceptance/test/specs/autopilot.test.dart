import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('a player who steps away has the computer play for them, and the '
      'table is told', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, carol, _] = await table.seatFourPlayers();

    expect(await bob.letsTheComputerPlay(), isA<Accepted>());

    await carol.isShown(
      (v) =>
          v.opponents.firstWhere((o) => o.id.value == 1).isPassed ||
          v.opponents.firstWhere((o) => o.id.value == 1).isPicker,
      what: 'the computer decide for Bob',
    );
    await alice.seesSeats(
      (seats) => seats[1].isAutopilot,
      what: 'Bob on autopilot',
    );
  });

  test(
    'a player who comes back before their turn decides it themselves',
    () async {
      final table = await game().createTable(deal: stackedDeal);
      final [alice, bob, carol, dave] = await table.seatFourPlayers();
      await alice.letsTheComputerPlay();

      expect(await alice.isBack(), isA<Accepted>());
      await bob.passes();
      await carol.passes();
      await dave.passes();

      final view = await alice.isShown(
        (v) => v.isMyTurnToAct,
        what: 'her own turn to pick',
      );
      expect(view.phase, isA<PickPhaseViewDto>());
      expect(alice.seats[0].isAutopilot, isFalse);
    },
  );
}
