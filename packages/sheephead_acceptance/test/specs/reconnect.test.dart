import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test(
    'a player who drops and reconnects sees the game as it stands',
    () async {
      final table = await game().createTable(deal: stackedDeal);
      final [_, bob, carol, _] = await table.seatFourPlayers();

      await carol.dropsConnection();
      await bob.picks();
      await carol.reconnects();

      final view = carol.latestView!;
      expect(view.phase, isA<BuryPhaseViewDto>());
      expect(
        view.opponents.firstWhere((o) => o.id.value == 1).isPicker,
        isTrue,
      );
      expect(view.hand.map((c) => c.label), contains('J♦'));
    },
  );

  test('a reconnected player plays on in the same seat', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [_, bob, carol, _] = await table.seatFourPlayers();
    await bob.picks();
    await bob.buries('AC AS');

    await carol.dropsConnection();
    await carol.reconnects();

    await carol.isShown(
      (v) => v.isMyTurnToAct && v.phase is StealPhaseViewDto,
      what: 'her steal offer',
    );
    expect(await carol.declinesTheSteal(), isA<Accepted>());
  });

  test('the others play on while a player is away', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, _, dave] = await table.seatFourPlayers();

    await dave.dropsConnection();
    expect(await bob.passes(), isA<Accepted>());
    await alice.sees(
      (v) => v.opponents.any((o) => o.id.value == 1 && o.isPassed),
    );
  });

  test('a second connection for the same seat takes over the first', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [_, bob, _, _] = await table.seatFourPlayers();
    final oldConnection = bob.connection;

    await bob.reconnects();

    expect(await bob.picks(), isA<Accepted>());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(oldConnection.isClosed, isTrue);
  });
}
