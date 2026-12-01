import 'dart:io';

import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Directory data;
  late IRunningServer server;
  late Game game;

  setUp(() async {
    data = await Directory.systemTemp.createTemp('sheephead-data');
    server = await startServer(testMode: true, dataDir: data.path);
    game = Game(server.baseUri);
  });

  tearDown(() async {
    game.close();
    await server.close();
    await data.delete(recursive: true);
  });

  /// Stops the server and starts a fresh process-state one on the same port
  /// and data directory, like a deploy.
  Future<void> restartTheServer() async {
    final port = server.baseUri.port;
    await server.close();
    server = await startServer(testMode: true, dataDir: data.path, port: port);
  }

  test('a game in progress survives a server restart', () async {
    final table = await game.createTable(deal: stackedDeal);
    final players = await table.seatFourPlayers();
    final [_, bob, carol, _] = players;
    await bob.picks();
    await bob.buries('AC AS');

    await restartTheServer();
    for (final player in players) {
      await player.reconnects();
    }

    final view = carol.latestView!;
    expect(view.phase, isA<StealPhaseViewDto>());
    expect(view.isMyTurnToAct, isTrue);
    expect(view.hand.map((c) => c.label), contains('J♦'));
    expect(await carol.declinesTheSteal(), isA<Accepted>());
  });

  test('seats stay taken across a restart', () async {
    final table = await game.createTable(deal: stackedDeal);
    await table.seatFourPlayers();

    await restartTheServer();

    final seats = await game.driver.get('/tables/${table.code}');
    expect(seats.status, 200);
    final names = [
      for (final seat in seats.body['seats']! as List) (seat as Map)['name'],
    ];
    expect(names, ['Alice', 'Bob', 'Carol', 'Dave']);
  });

  test('AI seats replay to the same state', () async {
    final table = await game.createTable(
      seed: 11,
      aiSeats: {1: AiKind.rules, 2: AiKind.rules, 3: AiKind.rules},
    );
    final alice = await table.join('Alice');
    final before = alice.latestView!;

    await restartTheServer();
    await alice.reconnects();

    final after = alice.latestView!;
    expect(after.hand, before.hand);
    expect(after.phase.runtimeType, before.phase.runtimeType);
    expect(after.isMyTurnToAct, before.isMyTurnToAct);
  });

  test('a player on autopilot is still on autopilot after a restart, and '
      'the moves made for them are kept', () async {
    final table = await game.createTable(deal: stackedDeal);
    final [alice, bob, _, _] = await table.seatFourPlayers();
    await bob.letsTheComputerPlay();
    final before = await alice.isShown(
      (v) => !v.opponents.firstWhere((o) => o.id.value == 1).isToAct,
      what: 'the computer decide for Bob',
    );

    await restartTheServer();
    await alice.reconnects();

    expect(alice.seats[1].isAutopilot, isTrue);
    final after = alice.latestView!;
    expect(
      after.opponents.firstWhere((o) => o.id.value == 1).isPassed,
      before.opponents.firstWhere((o) => o.id.value == 1).isPassed,
    );
  });

  test('a computer seated mid-game is still there after a restart', () async {
    final table = await game.createTable(deal: stackedDeal);
    final alice = await table.join('Alice');
    final bob = await table.join('Bob');
    final carol = await table.join('Carol');
    await bob.passes();
    await carol.passes();
    await alice.seatsAComputerIn(3);
    final before = await alice.isShown(
      (v) => v.isMyTurnToAct || v.phase is! PickPhaseViewDto,
      what: 'the computer act',
    );

    await restartTheServer();
    await alice.reconnects();

    final after = alice.latestView!;
    expect(after.phase.runtimeType, before.phase.runtimeType);
    expect(after.isMyTurnToAct, before.isMyTurnToAct);
    expect(
      after.opponents.firstWhere((o) => o.id.value == 3).isPassed,
      before.opponents.firstWhere((o) => o.id.value == 3).isPassed,
    );
  });
}
