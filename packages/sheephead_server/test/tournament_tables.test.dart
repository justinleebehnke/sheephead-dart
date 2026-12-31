import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeTable implements IGameTable {
  _FakeTable(this.code, this.openSeat);
  @override
  final String code;
  final int openSeat;

  int? score;
  @override
  int? finalScore(int seat) => seat == openSeat ? score : null;

  final _finished = Completer<void>();
  @override
  Future<void> get finished => _finished.future;

  /// The hand ends with the player scoring [points].
  Future<void> finish(int points) async {
    score = points;
    _finished.complete();
    await Future<void>.delayed(Duration.zero);
  }

  @override
  JoinResult join(String name) => Joined(seat: openSeat, token: 'tok-$code');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRegistry implements ITableRegistry {
  final opened = <CreateTableRequestDto>[];
  final tables = <String, _FakeTable>{};
  var isFull = false;

  @override
  OpenResult open(CreateTableRequestDto request) {
    if (isFull) return const TooManyTables();
    opened.add(request);
    final open = [
      0,
      1,
      2,
      3,
    ].firstWhere((s) => !request.aiSeats.containsKey(s));
    final table = _FakeTable('T${opened.length}', open);
    tables[table.code] = table;
    return Opened(table);
  }

  @override
  IGameTable? find(String code) => tables[code];
  @override
  void adopt(IGameTable table) {}
}

/// A tournament of [hands] hands dealt from seeds 11, 12, …, open from
/// 2027-01-09 until 2027-01-31.
class _FakeDesk implements ITournamentDesk {
  TournamentDto? tournament = tournamentOf('jan', 4);

  static TournamentDto tournamentOf(String id, int hands) => TournamentDto(
    id: id,
    name: 'January',
    startsAt: '2027-01-09T00:00:00.000Z',
    endsAt: '2027-01-31T00:00:00.000Z',
    seeds: [for (var i = 0; i < hands; i++) 11 + i],
  );

  @override
  TournamentDto? current() => tournament;
  @override
  bool create(String token, Object? json) => false;
}

class _FakeClock implements IClock {
  DateTime time = DateTime.utc(2027, 1, 10);
  @override
  DateTime now() => time;
}

class _FakeAi implements ITournamentAi {
  const _FakeAi(this.name, this.scored);
  @override
  final String name;
  final int scored;
  @override
  int points(TournamentDto tournament) => scored;
}

void main() {
  late _FakeRegistry registry;
  late MemoryRecordStore store;
  late _FakeDesk desk;
  late _FakeClock clock;
  late TournamentTables tables;
  var ais = const [_FakeAi('AI', 3)];

  TournamentTables build() =>
      TournamentTables(registry, store, desk, clock, ais);

  setUp(() {
    registry = _FakeRegistry();
    store = MemoryRecordStore();
    desk = _FakeDesk();
    clock = _FakeClock();
    ais = const [_FakeAi('AI', 3)];
    tables = build();
  });

  _FakeTable tableOf(TournamentPlayResult result) =>
      registry.tables[(result as TournamentSeat).code]!;

  /// [email] plays their next hand, scoring [points].
  Future<void> finishHand(String email, int points) =>
      tableOf(tables.play(email)).finish(points);

  test('with no tournament started, there is nothing to play', () {
    // Given
    desk.tournament = null;

    // Then
    expect(tables.play('ann@example.com'), isA<NoTournament>());
    expect(tables.progress('ann@example.com'), isNull);
  });

  test('a player is seated for the first hand, in seat 0, dealt from its '
      'seed, by the ranked rules', () {
    // When
    final seat = tables.play('ann@example.com') as TournamentSeat;

    // Then
    final request = registry.opened.single;
    expect((seat.hand, seat.seat), (1, 0));
    expect(request.aiSeats, {
      1: AiKind.rules,
      2: AiKind.rules,
      3: AiKind.rules,
    });
    expect(
      (
        request.seed,
        request.handsPerGame,
        request.allPass,
        request.isCountingAidAllowed,
        request.isLastTrickAutoPlayed,
        request.isKeptUntilOver,
      ),
      (11, 1, AllPassRule.redeal, false, false, true),
    );
  });

  test('a player who comes back is returned to their table', () {
    // Given
    final first = tables.play('ann@example.com') as TournamentSeat;

    // When
    final again = tables.play('ann@example.com') as TournamentSeat;

    // Then
    expect((again.code, again.hand), (first.code, 1));
  });

  test('a finished hand leads on to the next deal, one seat round', () async {
    // Given
    await finishHand('ann@example.com', 3);

    // When
    final next = tables.play('ann@example.com') as TournamentSeat;

    // Then
    expect((next.hand, next.seat, registry.opened.last.seed), (2, 1, 12));
  });

  test('everyone gets the same deals in the same seats', () async {
    // Given
    await finishHand('ann@example.com', 3);

    // When
    final bob = tables.play('bob@example.com') as TournamentSeat;

    // Then
    expect((bob.hand, bob.seat, registry.opened.last.seed), (1, 0, 11));
  });

  test('after the last hand the player is finished', () async {
    // Given
    for (var i = 0; i < 4; i++) {
      await finishHand('ann@example.com', 1);
    }

    // Then
    expect(tables.play('ann@example.com'), isA<TournamentFinished>());
  });

  test('after the deadline no new hand is dealt', () async {
    // Given
    await finishHand('ann@example.com', 1);
    clock.time = DateTime.utc(2027, 1, 31);

    // Then
    expect(tables.play('ann@example.com'), isA<TournamentClosed>());
  });

  test('the player\'s progress: hands finished and points', () async {
    // Given
    await finishHand('ann@example.com', 3);
    await finishHand('ann@example.com', -1);
    tables.play('ann@example.com');

    // When
    final p = tables.progress('ann@example.com')!;

    // Then
    expect(
      (p.name, p.endsAt, p.isOpen, p.length, p.played, p.points),
      ('January', '2027-01-31T00:00:00.000Z', true, 4, 2, 2),
    );
  });

  test('once the deadline passes the tournament is closed', () {
    // Given
    clock.time = DateTime.utc(2027, 2, 1);

    // When
    final p = tables.progress('ann@example.com')!;

    // Then
    expect(p.isOpen, isFalse);
  });

  test(
    'a score is kept the moment its hand ends, so it outlives the table',
    () async {
      // Given
      await finishHand('ann@example.com', 5);

      // When
      registry.tables.clear();

      // Then
      expect(tables.progress('ann@example.com')!.points, 5);
    },
  );

  test('a new tournament starts every player afresh', () async {
    // Given
    await finishHand('ann@example.com', 5);
    desk.tournament = _FakeDesk.tournamentOf('feb', 4);

    // When
    final seat = tables.play('ann@example.com') as TournamentSeat;

    // Then
    expect(seat.hand, 1);
    expect(tables.progress('ann@example.com')!.played, 0);
  });

  test('when the server holds all the tables it can, the player is told', () {
    // Given
    registry.isFull = true;

    // Then
    expect(tables.play('ann@example.com'), isA<TournamentTablesFull>());
  });

  test(
    'a hand left unfinished before a restart is scored when it ends',
    () async {
      // Given: after a restart the table is restored afresh
      final old = tableOf(tables.play('ann@example.com'));
      final table = _FakeTable(old.code, old.openSeat);
      registry.tables[old.code] = table;
      final restarted = build();

      // When
      await table.finish(6);
      registry.tables.clear();

      // Then
      expect(restarted.progress('ann@example.com')!.points, 6);
    },
  );

  group('the standings', () {
    List<(int, String, int, int, bool)> rowsOf(String email) => [
      for (final r in tables.standings(email))
        (r.place, r.aiName ?? r.email, r.played, r.points, r.isMe),
    ];

    test('those who played every hand lead, each group by points, equal '
        'points sharing a place', () async {
      // Given
      for (var i = 0; i < 4; i++) {
        await finishHand('ann@example.com', 1);
        await finishHand('bob@example.com', 1);
      }
      await finishHand('cal@example.com', 9);
      await finishHand('dee@example.com', 2);

      // When
      final rows = rowsOf('dee@example.com');

      // Then
      expect(rows, [
        (1, 'ann@example.com', 4, 4, false),
        (1, 'bob@example.com', 4, 4, false),
        (3, 'AI', 4, 3, false),
        (4, 'cal@example.com', 1, 9, false),
        (5, 'dee@example.com', 1, 2, true),
      ]);
    });

    test('shows the top ten, and the player with those either side', () async {
      // Given: 13 players, p00 best … p12 worst, all behind the AI
      for (var i = 0; i < 13; i++) {
        await finishHand('p${'$i'.padLeft(2, '0')}@example.com', 20 - i);
      }

      // When
      final rows = rowsOf('p12@example.com');

      // Then
      expect(rows.map((r) => r.$1), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14]);
    });

    test('hold the AI, even before anyone has played', () {
      // Then
      expect(rowsOf('ann@example.com'), [(1, 'AI', 4, 3, false)]);
    });

    test('hold every AI, each by its own name and points', () {
      // Given
      ais = const [_FakeAi('AI', 3), _FakeAi('Strongest', 5)];
      tables = build();

      // Then
      expect(rowsOf('ann@example.com'), [
        (1, 'Strongest', 4, 5, false),
        (2, 'AI', 4, 3, false),
      ]);
    });

    test('show the AI however far down it is', () async {
      // Given: twelve players finish ahead of the AI
      desk.tournament = _FakeDesk.tournamentOf('jan', 1);
      for (var i = 0; i < 12; i++) {
        await finishHand('p${'$i'.padLeft(2, '0')}@example.com', 20 - i);
      }

      // When
      final rows = rowsOf('p00@example.com');

      // Then
      expect(rows, hasLength(11));
      expect(rows.last, (13, 'AI', 1, 3, false));
    });
  });
}
