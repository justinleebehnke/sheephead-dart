import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final game = useServer();

  test('everyone is told who sits where and who is connected', () async {
    final table = await game().createTable(deal: stackedDeal);
    final alice = await table.join('Alice');
    final bob = await table.join('Bob');

    final seats = await alice.seesSeats(
      (s) => s.length == 4 && s[1].name == 'Bob' && s[1].isConnected,
      what: 'Bob arrive',
    );
    expect(seats.map((s) => s.kind), [
      TableSeatKind.human,
      TableSeatKind.human,
      TableSeatKind.open,
      TableSeatKind.open,
    ]);

    await bob.dropsConnection();
    await alice.seesSeats((s) => !s[1].isConnected, what: 'Bob leave');
  });

  test('everyone can see whose turn it is', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, ..._] = await table.seatFourPlayers();

    final bob = alice.latestView!.opponents.firstWhere((o) => o.id.value == 1);
    expect(bob.isToAct, isTrue);
  });

  test('a computer player can take an empty seat, and plays at once', () async {
    final table = await game().createTable(deal: stackedDeal);
    final alice = await table.join('Alice');
    final bob = await table.join('Bob');
    final carol = await table.join('Carol');
    await bob.passes();
    await carol.passes();

    // Dave's seat is empty, so the game waits on it.
    expect(
      alice.latestView!.opponents.firstWhere((o) => o.id.value == 3).isToAct,
      isTrue,
    );
    expect(await alice.seatsAComputerIn(3), isA<Accepted>());

    await alice.isShown(
      (v) => v.isMyTurnToAct || v.phase is! PickPhaseViewDto,
      what: 'the game move past the empty seat',
    );
    await alice.seesSeats(
      (s) => s[3].kind == TableSeatKind.ai,
      what: 'the computer in seat 3',
    );
  });

  test('a disconnected player\'s seat can be given to a computer', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, bob, _, _] = await table.seatFourPlayers();
    await bob.dropsConnection();
    await alice.seesSeats((s) => !s[1].isConnected, what: 'Bob leave');

    expect(await alice.seatsAComputerIn(1), isA<Accepted>());

    // The computer, now in Bob's seat, acts on his turn to pick.
    await alice.isShown(
      (v) => !v.opponents.firstWhere((o) => o.id.value == 1).isToAct,
      what: 'the computer act for Bob',
    );
  });

  test('a connected player\'s seat cannot be taken', () async {
    final table = await game().createTable(deal: stackedDeal);
    final [alice, ..._] = await table.seatFourPlayers();

    expect(await alice.seatsAComputerIn(1), isA<Rejected>());
  });
}
