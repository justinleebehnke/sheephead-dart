import 'dart:convert';
import 'dart:io';

import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

/// Launches the real server program as its own process, the way it runs in
/// production, and plays against it. Slow, so there are only a few.
void main() {
  late Process server;
  late Game game;

  setUpAll(() async {
    server = await Process.start(Platform.resolvedExecutable, [
      'run',
      '../sheephead_server/bin/server.dart',
      '--port',
      '0',
      '--test-mode',
    ]);
    final listening = RegExp(r'Listening on (http://\S+)');
    final address = await server.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .map(listening.firstMatch)
        .firstWhere((m) => m != null)
        .timeout(const Duration(seconds: 60));
    game = Game(Uri.parse(address!.group(1)!));
  });

  tearDownAll(() async {
    game.close();
    server.kill();
    await server.exitCode;
  });

  test('the real server program plays a hand', () async {
    final table = await game.createTable(deal: stackedDeal);
    final [alice, bob, _, _] = await table.seatFourPlayers();
    await bob.picks();
    await bob.buries('AC AS');
    await table.everyoneDeclinesTheSteal();
    await table.playOutTheHand();

    await alice.sees(
      (v) => v.phase is HandResultPhaseViewDto,
      what: 'the hand result',
    );
  });
}
