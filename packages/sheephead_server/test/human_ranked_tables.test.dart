import 'dart:async';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

/// Seats each joiner in the next seat until all are taken.
class _FakeTable implements IGameTable {
  _FakeTable(this.code, this.seatCount);
  @override
  final String code;
  final int seatCount;
  final joined = <String>[];

  @override
  bool isEndedEarly = false;
  @override
  void endEarly() => isEndedEarly = true;

  @override
  List<SeatDto> get seats => [
    for (var s = 0; s < seatCount; s++)
      SeatDto(
        kind: s < joined.length ? SeatKind.human : SeatKind.open,
        name: s < joined.length ? joined[s] : '',
      ),
  ];

  @override
  List<int> runningTotals = const [];

  @override
  bool isHandUnderway = true;

  final _stalled = StreamController<int>.broadcast(sync: true);
  @override
  Stream<int> get stalled => _stalled.stream;

  /// [seat] lets their decision's time run out.
  void stall(int seat) => _stalled.add(seat);

  final _finished = Completer<void>();
  @override
  Future<void> get finished => _finished.future;

  /// Set once the match is over.
  bool isOver = false;
  @override
  int? finalScore(int seat) =>
      isOver ? (runningTotals.isEmpty ? 0 : runningTotals[seat]) : null;

  /// The match is played to its end, with these totals.
  Future<void> finish(List<int> totals) async {
    runningTotals = totals;
    isOver = true;
    _finished.complete();
    await Future<void>.delayed(Duration.zero);
  }

  @override
  JoinResult join(String name) {
    if (joined.length == seatCount) return const TableFull();
    joined.add(name);
    return Joined(seat: joined.length - 1, token: 'tok-$code-${joined.length}');
  }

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
    final table = _FakeTable('T${opened.length}', request.seatCount);
    tables[table.code] = table;
    return Opened(table);
  }

  @override
  IGameTable? find(String code) => tables[code];
  @override
  void adopt(IGameTable table) {}
}

/// Remembers the seats it watches; [away] says a seat's player is gone.
class _FakeAwayWatch implements IAwayWatch {
  final watched = <(String, int)>[];
  final _onAway = <(String, int), void Function()>{};

  @override
  void watch(IGameTable table, int seat, void Function() onAway) {
    watched.add((table.code, seat));
    _onAway[(table.code, seat)] = onAway;
  }

  void away(String code, int seat) => _onAway[(code, seat)]!();
}

void main() {
  late _FakeAwayWatch away;
  late _FakeRegistry registry;
  late MemoryRecordStore store;
  late HumanRankedTables tables;

  setUp(() {
    registry = _FakeRegistry();
    store = MemoryRecordStore();
    away = _FakeAwayWatch();
    tables = HumanRankedTables(
      registry,
      store,
      away,
      const EloRater(),
      turnSeconds: 90,
    );
  });

  test('opening one asks for a table of 80 hands for people only, with no '
      'counting aids, kept until it is over', () {
    // When
    tables.open('ann@example.com', 'Ann', seats: 5);

    // Then
    final request = registry.opened.single;
    expect(
      (
        request.handsPerGame,
        request.seatCount,
        request.isHumanOnly,
        request.aiSeats.isEmpty,
        request.isCountingAidAllowed,
        request.isPartnerOddsShown,
        request.isFaceUp,
        request.isKeptUntilOver,
        request.turnSeconds,
      ),
      (80, 5, true, true, false, false, false, true, 90),
    );
  });

  test('the player who opens it is seated at its table', () {
    // When
    final result = tables.open('ann@example.com', 'Ann', seats: 4);

    // Then
    expect(result, isA<HumanRankedSeat>());
    final seat = result as HumanRankedSeat;
    expect((seat.code, seat.seat, seat.token), ('T1', 0, 'tok-T1-1'));
  });

  test('a player joining by its code is seated in the next seat', () {
    // Given
    tables.open('ann@example.com', 'Ann', seats: 4);

    // When
    final result = tables.join('ben@example.com', 'Ben', 'T1');

    // Then
    expect((result as HumanRankedSeat).seat, 1);
    expect(registry.tables['T1']!.joined, ['Ann', 'Ben']);
  });

  test('a player joining again gets their own seat back', () {
    // Given
    tables.open('ann@example.com', 'Ann', seats: 4);

    // When
    final result = tables.join('ann@example.com', 'Ann', 'T1');

    // Then
    final seat = result as HumanRankedSeat;
    expect((seat.seat, seat.token), (0, 'tok-T1-1'));
    expect(registry.tables['T1']!.joined, ['Ann']);
  });

  test('there is no match to join at a code it did not open', () {
    // Given: an ordinary table
    registry.open(const CreateTableRequestDto(rounds: 1));

    // When
    final result = tables.join('ben@example.com', 'Ben', 'T1');

    // Then
    expect(result, isA<NoSuchHumanRanked>());
  });

  test('once every seat is taken nobody else can join', () {
    // Given
    tables.open('ann@example.com', 'Ann', seats: 4);
    for (final name in ['ben', 'cat', 'dan']) {
      tables.join('$name@example.com', name, 'T1');
    }

    // When
    final result = tables.join('eve@example.com', 'Eve', 'T1');

    // Then
    expect(result, isA<HumanRankedFull>());
  });

  test('when the server holds all the tables it may, none is opened', () {
    // Given
    registry.isFull = true;

    // When
    final result = tables.open('ann@example.com', 'Ann', seats: 4);

    // Then
    expect(result, isA<HumanRankedTablesFull>());
  });

  test('a player\'s unfinished match is their current one', () {
    // Given
    tables.open('ann@example.com', 'Ann', seats: 4);
    tables.join('ben@example.com', 'Ben', 'T1');

    // Then
    expect(
      (tables.current('ann@example.com'), tables.current('ben@example.com')),
      ('T1', 'T1'),
    );
  });

  test('the latest unfinished match is the current one', () {
    // Given
    tables.open('ann@example.com', 'Ann', seats: 4);
    tables.open('ann@example.com', 'Ann', seats: 4);

    // Then
    expect(tables.current('ann@example.com'), 'T2');
  });

  test('a finished match is not current', () {
    // Given
    tables.open('ann@example.com', 'Ann', seats: 4);
    registry.tables['T1']!.isOver = true;

    // Then
    expect(tables.current('ann@example.com'), isNull);
  });

  test('a match whose table is gone is not current', () {
    // Given
    tables.open('ann@example.com', 'Ann', seats: 4);
    registry.tables.remove('T1');

    // Then
    expect(tables.current('ann@example.com'), isNull);
  });

  /// Ann opens T1 and Ben, Cat and Dan join it.
  void fillT1() {
    tables.open('ann@example.com', 'Ann', seats: 4);
    for (final name in ['ben', 'cat', 'dan']) {
      tables.join('$name@example.com', name, 'T1');
    }
  }

  test('nobody is watched while the table waits for players', () {
    // When
    tables.open('ann@example.com', 'Ann', seats: 4);
    tables.join('ben@example.com', 'Ben', 'T1');

    // Then
    expect(away.watched, isEmpty);
  });

  test('once every seat is taken, every player is watched', () {
    // When
    fillT1();

    // Then
    expect(away.watched, [('T1', 0), ('T1', 1), ('T1', 2), ('T1', 3)]);
  });

  test('a player gone too long ends the match for everyone', () {
    // Given
    fillT1();

    // When
    away.away('T1', 2);

    // Then
    expect(registry.tables['T1']!.isEndedEarly, isTrue);
    expect(tables.current('ann@example.com'), isNull);
  });

  test('a player gone between hands pauses the match, not ends it', () {
    // Given
    fillT1();
    registry.tables['T1']!.isHandUnderway = false;

    // When
    away.away('T1', 2);

    // Then
    expect(registry.tables['T1']!.isEndedEarly, isFalse);
    expect(tables.current('ann@example.com'), 'T1');
  });

  test('a match ended by a player leaving stays ended after a restart', () {
    // Given
    fillT1();
    away.away('T1', 2);
    final restored = _FakeTable('T1', 4)..joined.addAll(['a', 'b', 'c', 'd']);
    registry.tables['T1'] = restored;

    // When
    HumanRankedTables(registry, store, _FakeAwayWatch(), const EloRater());

    // Then
    expect(restored.isEndedEarly, isTrue);
  });

  test('after a restart, a full unfinished match is watched again', () {
    // Given
    fillT1();
    final watch = _FakeAwayWatch();

    // When
    HumanRankedTables(registry, store, watch, const EloRater());

    // Then
    expect(watch.watched, hasLength(4));
  });

  List<String> namesInOrder(String email) => [
    for (final row in tables.standings(email)) row.email.split('@').first,
  ];

  test('with no match played, nobody stands anywhere', () {
    // Then
    expect(tables.standings('ann@example.com'), isEmpty);
  });

  test('a finished match places its players by their points', () async {
    // Given
    fillT1();

    // When
    await registry.tables['T1']!.finish([-6, 12, 3, -9]);

    // Then
    expect(namesInOrder('ann@example.com'), ['ben', 'cat', 'ann', 'dan']);
  });

  test('a player who leaves is placed last, whatever their points', () {
    // Given
    fillT1();
    registry.tables['T1']!.runningTotals = [-6, 12, 3, -9];

    // When: Ben, in the lead, leaves
    away.away('T1', 1);

    // Then
    expect(namesInOrder('ann@example.com'), ['cat', 'ann', 'dan', 'ben']);
  });

  test('a row says the rating, the matches and whether it is provisional, '
      'and marks the asker', () async {
    // Given
    fillT1();

    // When
    await registry.tables['T1']!.finish([12, 3, -6, -9]);

    // Then
    final first = tables.standings('ann@example.com').first;
    expect(
      (
        first.place,
        first.email,
        first.rating.round(),
        first.matches,
        first.isProvisional,
        first.isMe,
      ),
      (1, 'ann@example.com', 1516, 1, true, true),
    );
  });

  test('a player who lets their time run out ends the match, placed '
      'last', () {
    // Given
    fillT1();
    registry.tables['T1']!
      ..isHandUnderway = false
      ..runningTotals = [-6, 12, 3, -9];

    // When: Ben, in the lead, stalls
    registry.tables['T1']!.stall(1);

    // Then
    expect(registry.tables['T1']!.isEndedEarly, isTrue);
    expect(namesInOrder('ann@example.com'), ['cat', 'ann', 'dan', 'ben']);
  });
}
