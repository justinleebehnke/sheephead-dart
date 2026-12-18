import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeDesk implements IDailyDesk {
  DailyDayDto? _today;
  final _past = <String, DailyDayDto>{};
  DailyDayDto? get day => _today;
  set day(DailyDayDto? next) {
    if (next != null) _past[next.date] = next;
    _today = next;
  }

  /// The day for [date] is no longer kept.
  void forget(String date) => _past.remove(date);

  @override
  DailyDayDto? today() => _today;
  @override
  bool upload(String token, Object? json) => false;
  @override
  Map<String, Object?>? todaysMatch() => null;
  @override
  DailyDayDto? dayFor(String date) => _past[date];
}

class _FakeTable implements IGameTable {
  _FakeTable(this.code, this.openSeat);
  @override
  final String code;
  final int openSeat;

  /// The player's score once the hand is over.
  int? score;
  @override
  int? finalScore(int seat) => seat == openSeat ? score : null;

  @override
  List<Object?> movesOf(int seat) =>
      seat == openSeat ? const ['move one', 'move two'] : const [];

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
  final tables = <String, IGameTable>{};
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

/// Its moments say which hand and how many moves, and which time it was
/// asked (so each hand's moments differ).
class _FakeReview implements IHandReview {
  var _asked = 0;
  @override
  List<Map<String, Object?>> costlyMoments(
    DailyHandDto hand,
    List<Object?> moves,
  ) => [
    {'seed': hand.seed, 'moves': moves.length, 'asked': _asked++},
  ];
}

DailyDayDto _day([String date = '2026-12-04']) => DailyDayDto(
  date: date,
  aiVersion: 'v9',
  hands: [
    for (final (i, seat) in const [2, 3, 0, 1].indexed)
      DailyHandDto(seed: 100 + i, seat: seat, best: 18, ai: 9, novice: -1),
  ],
);

List<int> points(DailyTables tables, String email) => [
  for (final hand in tables.results(email).hands) hand.points,
];

void main() {
  late _FakeDesk desk;
  late _FakeRegistry registry;
  late MemoryRecordStore store;
  late DailyTables tables;

  setUp(() {
    desk = _FakeDesk()..day = _day();
    registry = _FakeRegistry();
    store = MemoryRecordStore();
    tables = DailyTables(desk, registry, store, _FakeReview());
  });

  test('with no match today there is nothing to play', () {
    // Given
    desk.day = null;

    // Then
    expect(tables.play('ann@example.com'), isA<NoMatchToday>());
  });

  test('a player is seated for the first hand, in its seat', () {
    // When
    final play = tables.play('ann@example.com') as DailySeat;

    // Then
    expect(
      [play.code, play.token, play.seat, play.hand],
      ['T1', 'tok-T1', 2, 1],
    );
  });

  test('the table deals the day\'s hand by its rules: one hand, its seed, '
      'the computer in the other seats, helps off, no timer', () {
    // When
    tables.play('ann@example.com');

    // Then
    final request = registry.opened.single;
    expect(request.seed, 100);
    expect(request.handsPerGame, 1);
    expect(request.aiSeats, {
      0: AiKind.rules,
      1: AiKind.rules,
      3: AiKind.rules,
    });
    expect(request.allPass, AllPassRule.redeal);
    expect(request.isRoundOfDoublesCutEnabled, isFalse);
    expect(request.isCountingAidAllowed, isFalse);
    expect(request.isPartnerOddsShown, isFalse);
    expect(request.turnSeconds, 0);
  });

  test('the computer players choose every card, as when the day was '
      'chosen, and the table is kept until its hand is over', () {
    // When
    tables.play('ann@example.com');

    // Then
    final request = registry.opened.single;
    expect(request.isAutoLayDown, isFalse);
    expect(request.isLastTrickAutoPlayed, isFalse);
    expect(request.isKeptUntilOver, isTrue);
  });

  test('a player who comes back is returned to their table', () {
    // Given
    tables.play('ann@example.com');

    // When
    final again = tables.play('ann@example.com') as DailySeat;

    // Then
    expect(again.code, 'T1');
    expect(registry.opened, hasLength(1));
  });

  test('each player gets their own table', () {
    // Given
    tables.play('ann@example.com');

    // When
    final bo = tables.play('bo@example.com') as DailySeat;

    // Then
    expect(bo.code, 'T2');
  });

  test('who sits where is kept in the store, so it outlives the desk', () {
    // Given
    tables.play('ann@example.com');

    // When
    final again =
        DailyTables(
              desk,
              registry,
              store,
              _FakeReview(),
            ).play('ann@example.com')
            as DailySeat;

    // Then
    expect(again.code, 'T1');
  });

  test('when the server holds all the tables it can, the player is told', () {
    // Given
    registry.isFull = true;

    // Then
    expect(tables.play('ann@example.com'), isA<TablesFull>());
  });

  _FakeTable tableOf(DailyPlayResult play) =>
      registry.tables[(play as DailySeat).code]! as _FakeTable;

  test('a finished hand leads on to the next hand, from its seed and seat', () {
    // Given
    tableOf(tables.play('ann@example.com')).score = 3;

    // When
    final next = tables.play('ann@example.com') as DailySeat;

    // Then
    expect([next.hand, next.seat], [2, 3]);
    expect(registry.opened.last.seed, 101);
  });

  test('a player has no scores before playing, then one per finished hand', () {
    // Given
    final before = points(tables, 'ann@example.com');
    final first = tableOf(tables.play('ann@example.com'));
    final whilePlaying = points(tables, 'ann@example.com');

    // When
    first.score = 3;

    // Then
    expect(before, isEmpty);
    expect(whilePlaying, isEmpty);
    expect(points(tables, 'ann@example.com'), [3]);
  });

  test('after the last hand the day is done, with every hand scored', () {
    // Given
    for (final points in const [3, -6, 0, 9]) {
      tableOf(tables.play('ann@example.com')).score = points;
    }

    // When
    final again = tables.play('ann@example.com');

    // Then
    expect(again, isA<DayDone>());
    expect(points(tables, 'ann@example.com'), [3, -6, 0, 9]);
    expect(registry.opened, hasLength(4));
  });

  test('scores are kept in the store once seen, so they outlive the table', () {
    // Given
    final first = tables.play('ann@example.com') as DailySeat;
    tableOf(first).score = 3;
    points(tables, 'ann@example.com');

    // When
    registry.tables.remove(first.code);

    // Then
    expect(
      points(
        DailyTables(desk, registry, store, _FakeReview()),
        'ann@example.com',
      ),
      [3],
    );
  });

  test('with no match today there are no scores', () {
    // Given
    desk.day = null;

    // Then
    expect(points(tables, 'ann@example.com'), isEmpty);
  });

  void finishDay(String email, List<int> scores) {
    for (final points in scores) {
      tableOf(tables.play(email)).score = points;
    }
  }

  test('each finished hand is shown beside what the day found possible', () {
    // Given
    tableOf(tables.play('ann@example.com')).score = 3;

    // When
    final hand = tables.results('ann@example.com').hands.single;

    // Then
    expect([hand.points, hand.best, hand.ai, hand.novice], [3, 18, 9, -1]);
  });

  test('each finished hand names its seed and seat, to practise it', () {
    // Given
    finishDay('ann@example.com', [3, 3]);

    // When
    final hands = tables.results('ann@example.com').hands;

    // Then
    expect(
      [
        for (final hand in hands) [hand.seed, hand.seat],
      ],
      [
        [100, 2],
        [101, 3],
      ],
    );
  });

  group('today\'s leaderboard', () {
    test('is null until the player finishes the day', () {
      // Given
      finishDay('bo@example.com', [1, 1, 1, 1]);
      finishDay('ann@example.com', [3, 3, 3]);

      // Then
      expect(tables.leaderboard('ann@example.com'), isNull);
    });

    test('lists everyone who finished, best total first, ties sharing a '
        'place, with each hand\'s points and the player marked', () {
      // Given
      finishDay('bo@example.com', [1, 1, 1, 1]);
      finishDay('cy@example.com', [3, 3, 3, -1]);
      finishDay('di@example.com', [2]);
      finishDay('ann@example.com', [2, 2, 2, 2]);

      // When
      final rows = tables.leaderboard('ann@example.com')!;

      // Then
      expect(
        [
          for (final r in rows)
            (r.place, r.email, r.total, r.hands.join(' '), r.isMe),
        ],
        [
          (1, 'ann@example.com', 8, '2 2 2 2', true),
          (1, 'cy@example.com', 8, '3 3 3 -1', false),
          (3, 'bo@example.com', 4, '1 1 1 1', false),
        ],
      );
    });

    test('shows the top ten, and the player with their neighbours when '
        'further down', () {
      // Given: fifteen players with totals 15 down to 1; Ann has 3
      for (var i = 0; i < 15; i++) {
        if (15 - i != 3) finishDay('p$i@example.com', [15 - i, 0, 0, 0]);
      }
      finishDay('ann@example.com', [3, 0, 0, 0]);

      // When
      final rows = tables.leaderboard('ann@example.com')!;

      // Then
      expect(rows.map((r) => r.place), [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        12,
        13,
        14,
      ]);
      expect(rows.singleWhere((r) => r.isMe).place, 13);
    });
  });

  test('before the day is finished there is no place', () {
    // Given
    finishDay('ann@example.com', [3, 3, 3]);

    // Then
    expect(tables.results('ann@example.com').place, isNull);
  });

  test('a finished day is placed by its total among everyone who finished', () {
    // Given
    finishDay('bo@example.com', [9, 9, 9, 9]);
    finishDay('cy@example.com', [-9, 0, 0, 0]);
    finishDay('di@example.com', [99, 99]);

    // When
    finishDay('ann@example.com', [3, 3, 3, 3]);

    // Then
    final results = tables.results('ann@example.com');
    expect([results.place, results.of], [2, 3]);
  });

  test('equal totals share a place', () {
    // Given
    finishDay('bo@example.com', [3, 3, 3, 3]);

    // When
    finishDay('ann@example.com', [6, 6, 0, 0]);

    // Then
    final results = tables.results('ann@example.com');
    expect([results.place, results.of], [1, 2]);
  });

  test('a score is kept the moment its hand ends, so it outlives a table '
      'dropped before anyone asks', () async {
    // Given
    final first = tables.play('ann@example.com') as DailySeat;

    // When
    tableOf(first).finish(3);
    await Future<void>.delayed(Duration.zero);
    registry.tables.remove(first.code);

    // Then
    expect(
      points(
        DailyTables(desk, registry, store, _FakeReview()),
        'ann@example.com',
      ),
      [3],
    );
  });

  test('hands left unfinished before a restart are watched too', () async {
    // Given: after a restart, a table restored and its seat on record
    final restored = _FakeTable('T9', 2);
    registry.tables['T9'] = restored;
    store.add('2026-12-04-T9', {
      'kind': 'seat',
      'email': 'ann@example.com',
      'date': '2026-12-04',
      'code': 'T9',
      'token': 'tok-T9',
      'seat': 2,
      'hand': 1,
    });
    DailyTables(desk, registry, store, _FakeReview());

    // When
    restored.finish(5);
    await Future<void>.delayed(Duration.zero);
    registry.tables.remove('T9');

    // Then
    expect(
      points(
        DailyTables(desk, registry, store, _FakeReview()),
        'ann@example.com',
      ),
      [5],
    );
  });

  test('the player\'s moves are kept with their score, for looking back on '
      'the hand', () async {
    // Given
    final first = tables.play('ann@example.com') as DailySeat;

    // When
    tableOf(first).finish(3);
    await Future<void>.delayed(Duration.zero);

    // Then
    final kept = store.all().singleWhere((r) => r['kind'] == 'score');
    expect(kept['moves'], ['move one', 'move two']);
  });

  test(
    'a finished hand\'s costly moments are kept and shown with it',
    () async {
      // Given
      final first = tables.play('ann@example.com') as DailySeat;

      // When
      tableOf(first).finish(3);
      await Future<void>.delayed(Duration.zero);

      // Then
      expect(tables.results('ann@example.com').hands.single.moments, [
        {'seed': 100, 'moves': 2, 'asked': 0},
      ]);
    },
  );

  group('standings', () {
    /// [email] finishes each of [dates], scoring [points] a hand (the AI
    /// scores 9 a hand, 36 a day).
    void finishDays(String email, List<String> dates, {int points = 9}) {
      for (final date in dates) {
        desk.day = _day(date);
        finishDay(email, [points, points, points, points]);
      }
    }

    // 2026-12-07 is a Monday.
    const week = ['2026-12-07', '2026-12-08', '2026-12-09'];

    test('are empty when no one has played', () {
      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.week);

      // Then
      expect(rows, isEmpty);
    });

    test('place a player who finished three days this week, by their average '
        'against the AI', () {
      // Given
      finishDays('ann@example.com', week, points: 10);

      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.week);

      // Then
      final row = rows.single;
      expect(
        (row.place, row.email, row.days, row.avgVsAi, row.isMe),
        (1, 'ann@example.com', 3, 4.0, true),
      );
    });

    test('leave out a player with fewer than three days this week', () {
      // Given
      finishDays('ann@example.com', week.sublist(0, 2));

      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.week);

      // Then
      expect(rows, isEmpty);
    });

    test('rank the best average first, equal averages sharing a place', () {
      // Given
      finishDays('ann@example.com', week, points: 8);
      finishDays('bo@example.com', week, points: 10);
      finishDays('cy@example.com', week, points: 10);

      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.week);

      // Then
      expect(
        [for (final r in rows) (r.place, r.email)],
        [(1, 'bo@example.com'), (1, 'cy@example.com'), (3, 'ann@example.com')],
      );
    });

    test('this week starts on Monday: Sunday\'s day is last week\'s', () {
      // Given
      finishDays('ann@example.com', ['2026-12-06', ...week.sublist(0, 2)]);

      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.week);

      // Then
      expect(rows, isEmpty);
    });

    test('all time places a player with five days, from any week', () {
      // Given
      finishDays('ann@example.com', [
        '2026-11-20',
        '2026-12-01',
        '2026-12-06',
        ...week.sublist(0, 2),
      ]);

      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.allTime);

      // Then
      expect(
        [for (final r in rows) (r.email, r.days)],
        [('ann@example.com', 5)],
      );
    });

    test('all time leaves out a player with four days', () {
      // Given
      finishDays('ann@example.com', ['2026-12-01', ...week]);

      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.allTime);

      // Then
      expect(rows, isEmpty);
    });

    test('show the top ten, and the player with their neighbours', () {
      // Given: fifteen players, the n-th averaging n behind the AI
      for (var n = 1; n <= 15; n++) {
        finishDays('p$n@example.com', week, points: 9 - n);
      }

      // When
      final rows = tables.standings('p13@example.com', StandingsPeriod.week);

      // Then
      expect(
        [for (final r in rows) r.place],
        [
          1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13, 14, //
        ],
      );
      expect(rows.where((r) => r.isMe).single.email, 'p13@example.com');
    });

    test('with no match today, there is no week to show', () {
      // Given
      finishDays('ann@example.com', week);
      desk.day = null;

      // When
      final rows = tables.standings('ann@example.com', StandingsPeriod.week);

      // Then
      expect(rows, isEmpty);
    });
  });

  group('my history', () {
    test('is empty before a player has played', () {
      // When
      final history = tables.history('ann@example.com');

      // Then
      expect(history.days, isEmpty);
    });

    test('lists a finished day with its points beside the AI\'s', () {
      // Given
      finishDay('ann@example.com', [3, -2, 0, 6]);

      // When
      final day = tables.history('ann@example.com').days.single;

      // Then
      expect(
        (day.date, day.points, day.ai, day.vsAi),
        ('2026-12-04', 7, 36, -29),
      );
    });

    test('lists several days, newest first', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1, 1]);
      desk.day = _day('2026-12-06');
      finishDay('ann@example.com', [2, 2, 2, 2]);

      // When
      final days = tables.history('ann@example.com').days;

      // Then
      expect(days.map((d) => d.date), ['2026-12-06', '2026-12-04']);
    });

    test('leaves out a day the player did not finish', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1, 1]);
      desk.day = _day('2026-12-05');
      finishDay('ann@example.com', [1, 1]);

      // When
      final days = tables.history('ann@example.com').days;

      // Then
      expect(days.map((d) => d.date), ['2026-12-04']);
    });

    test('leaves out a day whose match is no longer kept', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1, 1]);
      desk.forget('2026-12-04');
      desk.day = _day('2026-12-05');

      // When
      final history = tables.history('ann@example.com');

      // Then
      expect(history.days, isEmpty);
    });

    test('counts the days played and the average against the AI', () {
      // Given
      finishDay('ann@example.com', [9, 9, 9, 9]);
      desk.day = _day('2026-12-05');
      finishDay('ann@example.com', [9, 9, 9, 10]);

      // When
      final history = tables.history('ann@example.com');

      // Then
      expect((history.daysPlayed, history.avgVsAi), (2, 0.5));
    });

    test('has no average before a day is finished', () {
      // When
      final history = tables.history('ann@example.com');

      // Then
      expect((history.daysPlayed, history.avgVsAi), (0, 0.0));
    });

    test('tells the current streak and the best one', () {
      // Given
      for (final date in ['2026-12-01', '2026-12-02', '2026-12-03']) {
        desk.day = _day(date);
        finishDay('ann@example.com', [1, 1, 1, 1]);
      }
      desk.day = _day('2026-12-05');
      finishDay('ann@example.com', [1, 1, 1, 1]);

      // When
      final history = tables.history('ann@example.com');

      // Then
      expect((history.streak, history.bestStreak), (1, 3));
    });

    test('shows only the player\'s own days', () {
      // Given
      finishDay('bo@example.com', [1, 1, 1, 1]);

      // When
      final history = tables.history('ann@example.com');

      // Then
      expect(history.days, isEmpty);
    });
  });

  group('a streak', () {
    test('has not begun before the day is finished', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1]);

      // Then
      expect(tables.results('ann@example.com').streak, 0);
    });

    test('is one once today is finished', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1, 1]);

      // Then
      expect(tables.results('ann@example.com').streak, 1);
    });

    test('counts the days in a row the match was finished', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1, 1]);
      desk.day = _day('2026-12-05');

      // When
      finishDay('ann@example.com', [1, 1, 1, 1]);

      // Then
      expect(tables.results('ann@example.com').streak, 2);
    });

    test('lives on through today until today is over', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1, 1]);

      // When
      desk.day = _day('2026-12-05');

      // Then
      expect(tables.results('ann@example.com').streak, 1);
    });

    test('is broken by a day missed, and starts again', () {
      // Given
      finishDay('ann@example.com', [1, 1, 1, 1]);
      desk.day = _day('2026-12-06');

      // When
      finishDay('ann@example.com', [1, 1, 1, 1]);

      // Then
      expect(tables.results('ann@example.com').streak, 1);
    });

    test('runs across the end of a month', () {
      // Given
      desk.day = _day('2026-11-30');
      finishDay('ann@example.com', [1, 1, 1, 1]);
      desk.day = _day('2026-12-01');

      // When
      finishDay('ann@example.com', [1, 1, 1, 1]);

      // Then
      expect(tables.results('ann@example.com').streak, 2);
    });
  });

  Future<void> finishHand(String email, int points) async {
    tableOf(tables.play(email)).finish(points);
    await Future<void>.delayed(Duration.zero);
  }

  test('a player sees only their own moments', () async {
    // Given
    await finishHand('bo@example.com', 1);

    // When
    await finishHand('ann@example.com', 1);

    // Then
    expect(
      tables.results('ann@example.com').hands.single.moments.single['asked'],
      1,
    );
  });

  test('a player sees only today\'s moments', () async {
    // Given
    finishDay('ann@example.com', [1, 1, 1]);
    await finishHand('ann@example.com', 1);
    desk.day = _day('2026-12-05');

    // When
    await finishHand('ann@example.com', 1);

    // Then
    expect(
      tables.results('ann@example.com').hands.single.moments.single['seed'],
      100,
    );
    expect(
      tables.results('ann@example.com').hands.single.moments.single['asked'],
      isNot(0),
    );
  });
}
