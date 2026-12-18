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
  void finish(int points) {
    score = points;
    _finished.complete();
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

/// The AI scores the seed's last digit less the seat.
class _FakeScorer implements IAiScorer {
  /// When set, the AI scores this on every hand instead.
  int? always;

  @override
  int aiPoints(int seed, int seat) => always ?? seed % 10 - seat;
}

/// Seeds 101, 102, 103, …
class _FakeSeeds implements ISeedSource {
  var _last = 100;
  @override
  int next() => ++_last;
}

/// Remembers what it watches; [leave] says the player at a table left.
class _FakeLeaveWatch implements ILeaveWatch {
  final watched = <(String, int)>[];
  final _onLeft = <String, void Function()>{};

  @override
  void watch(IGameTable table, int seat, void Function() onLeft) {
    watched.add((table.code, seat));
    _onLeft[table.code] = onLeft;
  }

  void leave(String code) => _onLeft[code]!();
}

/// Time set by the test: 2026-12-18 is a Friday.
class _FakeClock implements IClock {
  DateTime time = DateTime.utc(2026, 12, 18, 12);
  @override
  DateTime now() => time;
}

void main() {
  late _FakeRegistry registry;
  late MemoryRecordStore store;
  late _FakeLeaveWatch leaving;
  late _FakeScorer scorer;
  late _FakeClock clock;
  late RankedTables tables;

  RankedTables build() =>
      RankedTables(registry, store, scorer, _FakeSeeds(), leaving, clock);

  setUp(() {
    registry = _FakeRegistry();
    leaving = _FakeLeaveWatch();
    scorer = _FakeScorer();
    clock = _FakeClock();
    store = MemoryRecordStore();
    tables = build();
  });

  _FakeTable tableOf(RankedPlayResult result) =>
      registry.tables[(result as RankedSeat).code]!;

  /// [email] plays their next hand, which ends with them scoring [points].
  void finishHand(String email, int points) {
    tableOf(tables.play(email)).score = points;
  }

  test('a player is seated for the first hand, in seat 0, the computer '
      'in the others', () {
    // When
    final seat = tables.play('ann@example.com') as RankedSeat;

    // Then
    expect((seat.hand, seat.seat), (1, 0));
    expect(registry.opened.single.aiSeats, {
      1: AiKind.rules,
      2: AiKind.rules,
      3: AiKind.rules,
    });
  });

  test('the hand is dealt from a fresh seed, by the ranked rules: one hand, '
      'a passed hand redealt, no aids', () {
    // When
    tables.play('ann@example.com');

    // Then
    final request = registry.opened.single;
    expect(
      (
        request.seed,
        request.handsPerGame,
        request.allPass,
        request.isCountingAidAllowed,
        request.isRoundOfDoublesCutEnabled,
        request.isLastTrickAutoPlayed,
        request.isAutoLayDown,
        request.isKeptUntilOver,
      ),
      (101, 1, AllPassRule.redeal, false, false, false, false, true),
    );
  });

  test('a player who comes back is returned to their table', () {
    // Given
    final first = tables.play('ann@example.com') as RankedSeat;

    // When
    final again = tables.play('ann@example.com') as RankedSeat;

    // Then
    expect((again.code, again.hand), (first.code, 1));
  });

  test('each player gets their own table', () {
    // Given
    final ann = tables.play('ann@example.com') as RankedSeat;

    // When
    final bo = tables.play('bo@example.com') as RankedSeat;

    // Then
    expect(bo.code, isNot(ann.code));
  });

  test('a finished hand leads on to the next: a new seed, one seat round', () {
    // Given
    finishHand('ann@example.com', 3);

    // When
    final next = tables.play('ann@example.com') as RankedSeat;

    // Then
    expect((next.hand, next.seat), (2, 1));
    expect(registry.opened.last.seed, 102);
  });

  test('a match has 20 hands and none finished at first', () {
    // When
    final match = tables.match('ann@example.com');

    // Then
    expect(match.length, 20);
    expect(match.hands, isEmpty);
  });

  test('a finished hand is scored beside the AI\'s points from its seat', () {
    // Given: the first hand, seed 101 from seat 0; the AI scores 1
    finishHand('ann@example.com', 4);

    // When
    final hand = tables.match('ann@example.com').hands.single;

    // Then
    expect((hand.points, hand.ai, hand.vsAi), (4, 1, 3));
  });

  test('after 20 hands a new match begins', () {
    // Given
    for (var i = 0; i < 20; i++) {
      finishHand('ann@example.com', 0);
    }

    // When
    final next = tables.play('ann@example.com') as RankedSeat;

    // Then
    expect((next.hand, next.seat), (1, 0));
    expect(tables.match('ann@example.com').hands, isEmpty);
  });

  test('the finished match is shown until the next one starts', () {
    // Given
    for (var i = 0; i < 20; i++) {
      finishHand('ann@example.com', 0);
    }

    // When
    final match = tables.match('ann@example.com');

    // Then
    expect(match.hands, hasLength(20));
  });

  test('when the server holds all the tables it can, the player is told', () {
    // Given
    registry.isFull = true;

    // When
    final result = tables.play('ann@example.com');

    // Then
    expect(result, isA<RankedTablesFull>());
  });

  test('where a player sits and what they scored outlive the desk', () {
    // Given
    finishHand('ann@example.com', 4);
    tables.play('ann@example.com');

    // When
    final again = build();

    // Then
    expect(again.match('ann@example.com').hands.single.points, 4);
    expect((again.play('ann@example.com') as RankedSeat).hand, 2);
  });

  test(
    'a score is kept the moment its hand ends, so it outlives the table',
    () async {
      // Given
      final table = tableOf(tables.play('ann@example.com'));

      // When
      table.finish(5);
      await Future<void>.delayed(Duration.zero);
      registry.tables.clear();

      // Then
      expect(tables.match('ann@example.com').hands.single.points, 5);
    },
  );

  test('a hand left unfinished before a restart is watched too', () async {
    // Given: after a restart the table is restored afresh
    final old = tableOf(tables.play('ann@example.com'));
    final table = _FakeTable(old.code, old.openSeat);
    registry.tables[old.code] = table;
    final restarted = build();

    // When
    table.finish(6);
    await Future<void>.delayed(Duration.zero);
    registry.tables.clear();

    // Then
    expect(restarted.match('ann@example.com').hands.single.points, 6);
  });

  test('each hand is watched for the player leaving it', () {
    // When
    final seat = tables.play('ann@example.com') as RankedSeat;

    // Then
    expect(leaving.watched, [(seat.code, seat.seat)]);
  });

  test('a hand the player left counts, less a penalty against the AI', () {
    // Given
    final table = tableOf(tables.play('ann@example.com'));
    leaving.leave(table.code);

    // When
    table.score = 4;

    // Then
    final hand = tables.match('ann@example.com').hands.single;
    expect((hand.points, hand.ai, hand.vsAi, hand.hasLeft), (4, 1, 0, true));
  });

  test('a hand played to the end was not left', () {
    // When
    finishHand('ann@example.com', 4);

    // Then
    expect(tables.match('ann@example.com').hands.single.hasLeft, isFalse);
  });

  test('a hand unfinished before a restart is watched for leaving too', () {
    // Given
    final seat = tables.play('ann@example.com') as RankedSeat;
    leaving.watched.clear();

    // When
    build();

    // Then
    expect(leaving.watched, [(seat.code, seat.seat)]);
  });

  /// [email] finishes [count] hands, each [vsAi] against the AI.
  void finishHands(String email, int count, int vsAi) {
    scorer.always = 0;
    for (var i = 0; i < count; i++) {
      finishHand(email, vsAi);
      tables.match(email);
    }
  }

  group('the rating', () {
    test('a player with no hands has no rating yet', () {
      // When
      final rating = tables.rating('ann@example.com');

      // Then
      expect(
        (rating.hands, rating.perHand, rating.isProvisional),
        (0, 0.0, true),
      );
    });

    test('is the average a hand against the AI', () {
      // Given
      finishHands('ann@example.com', 2, 3);
      finishHands('ann@example.com', 1, -3);

      // When
      final rating = tables.rating('ann@example.com');

      // Then
      expect((rating.hands, rating.perHand), (3, 1.0));
    });

    test('runs across matches', () {
      // Given
      finishHands('ann@example.com', 25, 2);

      // When
      final rating = tables.rating('ann@example.com');

      // Then
      expect((rating.hands, rating.perHand), (25, 2.0));
    });

    test('counts only the last 400 hands', () {
      // Given
      finishHands('ann@example.com', 20, -5);
      finishHands('ann@example.com', 400, 1);

      // When
      final rating = tables.rating('ann@example.com');

      // Then
      expect((rating.hands, rating.perHand), (400, 1.0));
    });

    test('is provisional below 100 hands', () {
      // Given
      finishHands('ann@example.com', 99, 1);

      // When
      final rating = tables.rating('ann@example.com');

      // Then
      expect(rating.isProvisional, isTrue);
    });

    test('is settled from 100 hands', () {
      // Given
      finishHands('ann@example.com', 100, 1);

      // When
      final rating = tables.rating('ann@example.com');

      // Then
      expect(rating.isProvisional, isFalse);
    });

    test('leaves out a hand still being played', () {
      // Given
      finishHands('ann@example.com', 1, 2);
      tables.play('ann@example.com');

      // When
      final rating = tables.rating('ann@example.com');

      // Then
      expect(rating.hands, 1);
    });
  });

  group('the standings', () {
    List<(int, String, int, double, bool)> rowsOf(
      String email,
      StandingsPeriod period,
    ) => [
      for (final r in tables.standings(email, period))
        (r.place, r.email, r.hands, r.perHand, r.isMe),
    ];

    test('this week places no one before they finish 20 hands', () {
      // Given
      finishHands('ann@example.com', 19, 2);

      // When
      final rows = rowsOf('ann@example.com', StandingsPeriod.week);

      // Then
      expect(rows, isEmpty);
    });

    test('this week places a player by their average a hand this week', () {
      // Given
      finishHands('ann@example.com', 20, 2);

      // When
      final rows = rowsOf('ann@example.com', StandingsPeriod.week);

      // Then
      expect(rows, [(1, 'ann@example.com', 20, 2.0, true)]);
    });

    test('this week starts on Monday', () {
      // Given
      clock.time = DateTime.utc(2026, 12, 13, 23);
      finishHands('ann@example.com', 20, -4);
      clock.time = DateTime.utc(2026, 12, 14);
      finishHands('ann@example.com', 20, 1);

      // When
      final rows = rowsOf('ann@example.com', StandingsPeriod.week);

      // Then
      expect(rows, [(1, 'ann@example.com', 20, 1.0, true)]);
    });

    test('all time places a player once their rating is settled, by it', () {
      // Given
      finishHands('ann@example.com', 99, 1);
      finishHands('bob@example.com', 100, 2);

      // When
      final rows = rowsOf('ann@example.com', StandingsPeriod.allTime);

      // Then
      expect(rows, [(1, 'bob@example.com', 100, 2.0, false)]);
    });

    test('the best average leads, and equal averages share a place', () {
      // Given
      finishHands('ann@example.com', 20, 1);
      finishHands('bob@example.com', 20, 3);
      finishHands('cal@example.com', 20, 1);

      // When
      final rows = rowsOf('cal@example.com', StandingsPeriod.week);

      // Then
      expect(rows, [
        (1, 'bob@example.com', 20, 3.0, false),
        (2, 'ann@example.com', 20, 1.0, false),
        (2, 'cal@example.com', 20, 1.0, true),
      ]);
    });

    test('shows the top ten, and the player with those either side', () {
      // Given: 13 players, p00 best … p12 worst
      for (var i = 0; i < 13; i++) {
        finishHands('p${'$i'.padLeft(2, '0')}@example.com', 20, 20 - i);
      }

      // When
      final rows = rowsOf('p12@example.com', StandingsPeriod.week);

      // Then
      expect(rows.map((r) => r.$1), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13]);
    });
  });
}
