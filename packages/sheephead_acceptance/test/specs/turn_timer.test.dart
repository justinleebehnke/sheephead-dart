import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  bool bobHasDecided(PlayerViewDto v) {
    final bob = v.opponents.firstWhere((o) => o.id.value == 1);
    return bob.isPassed || bob.isPicker;
  }

  test('everyone is shown whose turn is being timed', () async {
    final table = await game().createTable(deal: stackedDeal, turnSeconds: 30);
    final [alice, ..._] = await table.seatFourPlayers();

    final clock = await alice.seesTurnClock(
      (c) => c?.seat == 1,
      what: "Bob's turn being timed",
    );
    expect(clock!.secondsLeft, inInclusiveRange(1, 30));
    expect(clock.canExtend, isTrue);
  });

  test('when time runs out the computer decides for the player', () async {
    final table = await game().createTable(deal: stackedDeal, turnSeconds: 1);
    final [alice, ..._] = await table.seatFourPlayers();

    await alice.sees(bobHasDecided, what: 'the computer decide for Bob');
  });

  test('a player who asks for more time keeps their turn', () async {
    final table = await game().createTable(deal: stackedDeal, turnSeconds: 1);
    final [alice, bob, ..._] = await table.seatFourPlayers();

    expect(await bob.asksForMoreTime(), isA<Accepted>());
    await Future<void>.delayed(const Duration(milliseconds: 1500));

    expect(bob.isToAct, isTrue);
    expect(bobHasDecided(alice.latestView!), isFalse);
    expect(await bob.asksForMoreTime(), isA<Rejected>(), reason: 'only once');
  });

  test('a table is untimed unless it is set to be', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, ..._] = await table.seatFourPlayers();

    expect(alice.turnClock, isNull);
  });
}
