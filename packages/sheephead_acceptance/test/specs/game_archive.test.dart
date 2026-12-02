import 'dart:convert';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

import '../support/harness.dart';
import '../support/replay.dart';

void main() {
  final game = useServer(adminToken: 'maintainer-secret');

  test('a finished game is kept, with every move, who sat where and how it '
      'ended', () async {
    // Given
    final table = await game().createTable(rounds: 1, seed: 7);
    await table.seatFourPlayers();

    // When
    for (var hand = 0; hand < 4; hand++) {
      final picker = await table.playerToAct<PickPhaseViewDto>();
      await picker.picks();
      await picker.buries(picker.latestView!.hand.skip(6).map(_code).join(' '));
      await table.everyoneDeclinesTheSteal();
      await table.playOutTheHand();
    }
    await table.players.first.sees(
      (v) => v.phase is GameResultPhaseViewDto,
      what: 'the final standings',
    );

    // Then
    final games = await game().archivedGames('maintainer-secret');
    expect(games, hasLength(1));
    final kept = games!.single;
    expect(kept['code'], table.code);
    expect(kept['isFinished'], isTrue);
    expect((kept['request']! as Map)['seed'], 7);
    expect(
      [for (final s in kept['seats']! as List) (s as Map)['name']],
      ['Alice', 'Bob', 'Carol', 'Dave'],
    );
    // The moves alone, replayed from the seed, are the whole game.
    expect(replayStandings(kept), {
      for (final s in kept['standings']! as List)
        (s as Map)['seat'] as int: s['total'] as int,
    });
    expect((kept['standings']! as List), hasLength(4));
    expect(kept['version'], sheepheadVersion);
    expect(kept['archivedAt'], isA<String>());
  });

  test('a game kept for study never holds a seat\'s secret token', () async {
    // Given
    final table = await game().createTable(
      rounds: 1,
      seed: 7,
      aiSeats: {1: AiKind.rules, 2: AiKind.rules, 3: AiKind.rules},
    );
    final alice = await table.join('Alice');

    // When: the game plays to its end, Alice on autopilot.
    await alice.letsTheComputerPlay();
    await alice.sees(
      (v) => v.phase is GameResultPhaseViewDto,
      what: 'the final standings',
    );

    // Then
    final kept = (await game().archivedGames('maintainer-secret'))!.single;
    expect(jsonEncode(kept), isNot(contains('token')));
    final seats = {for (final m in kept['moves']! as List) (m as Map)['seat']};
    expect(seats, containsAll([0, 1, 2, 3]), reason: 'computer moves too');
    expect(replayStandings(kept), isNotNull);
  });

  test('nobody else can read the archive', () async {
    expect(await game().archivedGames('a guess'), isNull);
  });
}

String _code(Card card) => card.label
    .replaceAll('♣', 'C')
    .replaceAll('♦', 'D')
    .replaceAll('♥', 'H')
    .replaceAll('♠', 'S');
