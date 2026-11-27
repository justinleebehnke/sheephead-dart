import 'dart:io';

import 'package:sheephead_acceptance/sheephead_acceptance.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

/// Plays against an already-running production server, e.g. the Docker
/// image or the live deploy:
///
///     SHEEPHEAD_SERVER=http://localhost:8080 dart test test/specs/deployed_server.test.dart
///
/// Skipped when SHEEPHEAD_SERVER is not set. Production refuses test hooks, so
/// these hands are shuffled, and the specs only rely on what holds for any deal.
void main() {
  final address = Platform.environment['SHEEPHEAD_SERVER'];
  final skip = address == null ? 'SHEEPHEAD_SERVER is not set' : null;
  late Game game;

  setUp(() => game = Game(Uri.parse(address!)));
  tearDown(() => game.close());

  test('four players play a shuffled hand to its result', () async {
    final table = await game.createTable();
    final players = await table.seatFourPlayers();

    final picker = await table.playerToAct<PickPhaseViewDto>();
    await picker.picks();
    final hand = picker.latestView!.hand;
    final announced =
        (picker.latestView!.phase as BuryPhaseViewDto).announcedBuryCards;
    final bury = hand.where((c) => !announced.contains(c)).take(2);
    expect(
      await picker.buries(bury.map(game.codec.encodeCard).join(' ')),
      isA<Accepted>(),
    );
    await table.everyoneDeclinesTheSteal();
    await table.playOutTheHand();

    for (final player in players) {
      await player.sees(
        (v) => v.phase is HandResultPhaseViewDto,
        what: 'the hand result',
      );
    }
  }, skip: skip);

  test('test hooks are refused', () async {
    final response = await game.driver.post('/tables', {'deal': stackedDeal});
    expect(response.status, 403);
  }, skip: skip);
}
