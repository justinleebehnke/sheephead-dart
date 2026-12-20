import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _CountingTokens implements ITokenSource {
  int _next = 0;

  @override
  String token() => 'token-${_next++}';

  @override
  String tableCode() => 'CODE${_next++}';
}

class _MemoryStore implements ITableStore {
  final Map<String, Map<String, Object?>> records = {};

  @override
  void save(String code, Map<String, Object?> record) => records[code] = record;

  @override
  List<Map<String, Object?>> loadAll() => records.values.toList();

  @override
  void delete(String code) => records.remove(code);
}

TableFactory _factory(ITableStore store, {ITurnTimers? timers}) => TableFactory(
  const EngineFactory(),
  const AiFactory(),
  _CountingTokens(),
  store,
  const ProtocolCodec(),
  timers: timers ?? _ManualTimers(),
);

/// Time stands still until a test fires the timers.
class _ManualTimers implements ITurnTimers {
  final pending = <void Function()>[];

  @override
  void Function() after(Duration delay, void Function() fire) {
    pending.add(fire);
    return () => pending.remove(fire);
  }

  void fireAll() {
    for (final fire in List.of(pending)) {
      pending.remove(fire);
      fire();
    }
  }
}

IGameTable _table({
  Map<int, AiKind> aiSeats = const {},
  ITableStore? store,
  bool allowObservers = false,
  bool isHumanOnly = false,
}) => _factory(store ?? _MemoryStore()).create(
  'ABCD',
  CreateTableRequestDto(
    rounds: 1,
    seed: 1,
    aiSeats: aiSeats,
    isObservingAllowed: allowObservers,
    isHumanOnly: isHumanOnly,
  ),
);

void main() {
  group('a table for people only', () {
    test('refuses a computer player in an open seat', () {
      // Given
      final table = _table(isHumanOnly: true);
      table.join('Ann');

      // When
      final result = table.seatAi(0, 1);

      // Then
      expect(result, isA<Rejected>());
    });

    test('refuses to let the computer play for a seated player', () {
      // Given
      final table = _table(isHumanOnly: true);
      table.join('Ann');

      // When
      final result = table.setAutopilot(0, on: true);

      // Then
      expect(result, isA<Rejected>());
    });

    test('takes no move until every seat holds a person', () {
      // Given: only the first player has sat down
      final table = _table(isHumanOnly: true);
      table.join('Ann');
      final acting = table.session.spectatorView().revealed!.actingId!;

      // When
      final result = table.submit(acting.value, PassCommandDto(acting));

      // Then
      expect(result, isA<Rejected>());
    });

    test('once every seat is taken and everyone is here, play begins', () {
      // Given
      final table = _table(isHumanOnly: true);
      for (final (seat, name) in ['Ann', 'Ben', 'Cat', 'Dan'].indexed) {
        table.join(name);
        table.connect(seat, () {});
      }
      final acting = table.session.spectatorView().revealed!.actingId!;

      // When
      final result = table.submit(acting.value, PassCommandDto(acting));

      // Then
      expect(result, isA<Accepted>());
    });

    test('ended early, it takes no more moves', () {
      // Given
      final table = _table(isHumanOnly: true);
      for (final name in ['Ann', 'Ben', 'Cat', 'Dan']) {
        table.join(name);
      }
      final acting = table.session.spectatorView().revealed!.actingId!;

      // When
      table.endEarly();

      // Then
      expect(
        table.submit(acting.value, PassCommandDto(acting)),
        isA<Rejected>(),
      );
      expect(table.isEndedEarly, isTrue);
    });

    test('before any hand is scored, everyone stands at 0', () {
      // Then
      expect(_table(isHumanOnly: true).runningTotals, [0, 0, 0, 0]);
    });

    /// Each seat's connection, by which it is closed or dropped.
    final closes = [for (var seat = 0; seat < 4; seat++) () {}];

    /// Four seated and connected at a table for people only.
    IGameTable fullAndHere() {
      final table = _table(isHumanOnly: true);
      for (var seat = 0; seat < 4; seat++) {
        table.join('P$seat');
        table.connect(seat, closes[seat]);
      }
      return table;
    }

    PlayerId actingIn(IGameTable table) =>
        table.session.spectatorView().revealed!.actingId!;

    test('no hand is underway before anyone has moved in it', () {
      // Then
      expect(fullAndHere().isHandUnderway, isFalse);
    });

    test('a hand is underway once a move has been made in it', () {
      // Given
      final table = fullAndHere();
      final acting = actingIn(table);

      // When
      table.submit(acting.value, PassCommandDto(acting));

      // Then
      expect(table.isHandUnderway, isTrue);
    });

    test('between hands, nobody moves while a player is away', () {
      // Given
      final table = fullAndHere();
      final acting = actingIn(table);
      final away = (acting.value + 1) % 4;
      table.disconnect(away, closes[away]);

      // When
      final result = table.submit(acting.value, PassCommandDto(acting));

      // Then
      expect(result, isA<Rejected>());
    });

    test('mid-hand, the others play on while a player is away', () {
      // Given
      final table = fullAndHere();
      final first = actingIn(table);
      table.submit(first.value, PassCommandDto(first));
      table.disconnect(first.value, closes[first.value]);
      final next = actingIn(table);

      // When
      final result = table.submit(next.value, PassCommandDto(next));

      // Then
      expect(result, isA<Accepted>());
    });

    test('says it is for people only', () {
      // Then
      expect(
        (_table(isHumanOnly: true).isHumanOnly, _table().isHumanOnly),
        (true, false),
      );
    });

    test('is still a table for people only after a restart', () {
      // Given
      final store = _MemoryStore();
      _table(isHumanOnly: true, store: store).join('Ann');

      // When
      final table = _factory(store).restore(store.loadAll().single)!;

      // Then
      expect(table.seatAi(0, 1), isA<Rejected>());
    });
  });

  test('players take the open seats in order', () {
    final table = _table();

    final seats = [
      for (final name in ['Alice', 'Bob', 'Carol', 'Dave'])
        (table.join(name) as Joined).seat,
    ];

    expect(seats, [0, 1, 2, 3]);
  });

  test('each player gets their own token, which finds their seat', () {
    final table = _table();
    final alice = table.join('Alice') as Joined;
    final bob = table.join('Bob') as Joined;

    expect(alice.token, isNot(bob.token));
    expect(table.seatFor(alice.token), 0);
    expect(table.seatFor(bob.token), 1);
    expect(table.seatFor('stranger'), isNull);
  });

  test('a fifth player finds the table full', () {
    final table = _table();
    for (final name in ['A', 'B', 'C', 'D']) {
      table.join(name);
    }

    expect(table.join('Eve'), isA<TableFull>());
  });

  test('AI seats are skipped when players join', () {
    final table = _table(aiSeats: {0: AiKind.passive, 2: AiKind.passive});

    expect((table.join('Bob') as Joined).seat, 1);
    expect((table.join('Dave') as Joined).seat, 3);
    expect(table.join('Eve'), isA<TableFull>());
  });

  test('the seat list says who sits where', () {
    final table = _table(aiSeats: {3: AiKind.passive});
    table.join('Alice');

    expect(
      [for (final s in table.seats) '${s.kind.name}:${s.name}'],
      ['human:Alice', 'open:', 'open:', 'ai:passive'],
    );
  });

  test('AI seats act at once, before any human arrives', () {
    final table = _table(
      aiSeats: {1: AiKind.passive, 2: AiKind.passive, 3: AiKind.passive},
    );

    final view = table.session.viewFor(const PlayerId(0));
    expect(view.isMyTurnToAct, isTrue);
    expect(view.opponents.where((o) => o.isPassed), hasLength(3));
  });

  test('a new connection to a seat closes the one before it', () {
    final table = _table();
    final closed = <String>[];

    table.connect(0, () => closed.add('first'));
    table.connect(1, () => closed.add('other seat'));
    table.connect(0, () => closed.add('second'));

    expect(closed, ['first']);
  });

  group('observers', () {
    test('are turned away unless the table allows them', () {
      expect(_table().observe('Janice'), isA<ObservingNotAllowed>());
    });

    test('get a token of their own, which finds no seat', () {
      // Given
      final table = _table(allowObservers: true);

      // When
      final watching = table.observe('Janice') as Observing;

      // Then
      expect(table.observerFor(watching.token), 'Janice');
      expect(table.seatFor(watching.token), isNull);
    });

    test('are listed while connected, and the table is told', () {
      // Given
      final table = _table(allowObservers: true);
      final watching = table.observe('Janice') as Observing;
      var changes = 0;
      table.seatChanges.listen((_) => changes++);
      void close() {}

      // When
      table.connectObserver(watching.token, close);

      // Then
      expect(table.observers, ['Janice']);
      expect(changes, 1);

      // When
      table.disconnectObserver(watching.token, close);

      // Then
      expect(table.observers, isEmpty);
      expect(changes, 2);
    });

    test('take no seat', () {
      // Given
      final table = _table(allowObservers: true);

      // When
      table.observe('Janice');

      // Then
      expect((table.join('Alice') as Joined).seat, 0);
    });
  });

  test('a five-seat table seats five, and the dealer sits out', () {
    // Given
    final table = _factory(_MemoryStore()).create(
      'ABCD',
      const CreateTableRequestDto(rounds: 1, seed: 1, seatCount: 5),
    );

    // When
    final seats = [
      for (final name in ['A', 'B', 'C', 'D', 'E'])
        (table.join(name) as Joined).seat,
    ];

    // Then
    expect(seats, [0, 1, 2, 3, 4]);
    expect(table.join('F'), isA<TableFull>());
    expect(table.session.viewFor(const PlayerId(0)).isISittingOut, isTrue);
  });

  group('turn timer at a table for people only', () {
    final closes = [for (var seat = 0; seat < 4; seat++) () {}];

    IGameTable timed(_ManualTimers timers) {
      final table = _factory(_MemoryStore(), timers: timers).create(
        'ABCD',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 1,
          turnSeconds: 90,
          isHumanOnly: true,
        ),
      );
      for (var seat = 0; seat < 4; seat++) {
        table.join('P$seat');
        table.connect(seat, closes[seat]);
      }
      return table;
    }

    test('when time runs out nobody moves for the player: they are '
        'reported as stalling', () {
      // Given
      final timers = _ManualTimers();
      final table = timed(timers);
      final stalled = <int>[];
      table.stalled.listen(stalled.add);

      // When
      timers.fireAll();

      // Then
      expect(stalled, [1]);
      expect(table.session.viewFor(const PlayerId(1)).isMyTurnToAct, isTrue);
    });

    test('while the match is paused, nobody is timed', () {
      // Given
      final table = timed(_ManualTimers());

      // When: a player is away before the hand has begun
      table.disconnect(2, closes[2]);

      // Then
      expect(table.turnClock, isNull);
    });

    test('once everyone is back, the decision is timed again', () {
      // Given
      final table = timed(_ManualTimers());
      table.disconnect(2, closes[2]);

      // When
      table.connect(2, closes[2]);

      // Then
      expect(table.turnClock!.seat, 1);
    });

    test('an ordinary table reports no stalls', () {
      // Then
      expect(_table().stalled, emitsDone);
    });
  });

  group('turn timer', () {
    IGameTable timed(_ManualTimers timers, {int joined = 4}) {
      final table = _factory(_MemoryStore(), timers: timers).create(
        'ABCD',
        const CreateTableRequestDto(rounds: 1, seed: 1, turnSeconds: 15),
      );
      for (final name in ['Alice', 'Bob', 'Carol', 'Dave'].take(joined)) {
        table.join(name);
      }
      return table;
    }

    test('times the decision of the player whose turn it is', () {
      // When
      final table = timed(_ManualTimers());

      // Then
      expect(table.turnClock!.seat, 1);
      expect(table.turnClock!.secondsLeft, 15);
    });

    test('does not time an empty seat', () {
      // When
      final table = timed(_ManualTimers(), joined: 1);

      // Then
      expect(table.turnClock, isNull);
    });

    test('when time runs out the computer makes the move', () {
      // Given
      final timers = _ManualTimers();
      final table = timed(timers);

      // When
      timers.fireAll();

      // Then
      expect(table.session.viewFor(const PlayerId(1)).isMyTurnToAct, isFalse);
      expect(table.turnClock!.seat, isNot(1));
    });

    test('does not time a player the computer is already playing for', () {
      // Given
      final table = timed(_ManualTimers());
      table.submit(1, const PassCommandDto(PlayerId(1)));

      // When
      table.setAutopilot(2, on: true);

      // Then
      expect(table.turnClock?.seat, isNot(2));
    });

    test('more time is given to the player whose turn it is, once', () {
      // Given
      final table = timed(_ManualTimers());
      var changes = 0;
      table.turnClockChanges.listen((_) => changes++);

      // When
      final asked = table.extendTurn(1);

      // Then
      expect(asked, isA<Accepted>());
      expect(table.turnClock!.secondsLeft, 60);
      expect(changes, 1);
      expect(table.extendTurn(1), isA<Rejected>());
      expect(table.extendTurn(0), isA<Rejected>());
    });

    test('a table without a timer times nothing', () {
      expect(_table().turnClock, isNull);
    });
  });

  group('autopilot', () {
    /// Everyone seated; Bob (seat 1) is first to pick.
    IGameTable seated({ITableStore? store}) {
      final table = _table(store: store);
      for (final name in ['Alice', 'Bob', 'Carol', 'Dave']) {
        table.join(name);
      }
      return table;
    }

    test('the computer decides for a player who steps away', () {
      // Given
      final table = seated();

      // When
      final result = table.setAutopilot(1, on: true);

      // Then
      expect(result, isA<Accepted>());
      expect(table.session.viewFor(const PlayerId(1)).isMyTurnToAct, isFalse);
    });

    test('the seat list says the computer is playing for them', () {
      // Given
      final table = seated();
      var changes = 0;
      table.seatChanges.listen((_) => changes++);

      // When
      table.setAutopilot(1, on: true);

      // Then
      expect(table.seats[1].isAutopilot, isTrue);
      expect(changes, greaterThan(0));
    });

    test('a player who is back decides for themselves again', () {
      // Given
      final table = seated();
      table.setAutopilot(2, on: true);

      // When
      table.setAutopilot(2, on: false);
      table.submit(1, const PassCommandDto(PlayerId(1)));

      // Then
      expect(table.seats[2].isAutopilot, isFalse);
      expect(table.session.viewFor(const PlayerId(2)).isMyTurnToAct, isTrue);
    });

    test('only a seated player can hand their seat to the computer', () {
      expect(_table().setAutopilot(1, on: true), isA<Rejected>());
    });

    test('the moves made for them are kept like anyone\'s', () {
      // Given
      final store = _MemoryStore();
      final table = seated(store: store);

      // When
      table.setAutopilot(1, on: true);

      // Then
      final commands = store.records['ABCD']!['commands']! as List;
      expect(commands.where((c) => (c as Map)['command'] != null), isNotEmpty);
    });

    test('a restored table keeps the player on autopilot, without repeating '
        'the moves already made', () {
      // Given
      final store = _MemoryStore();
      final table = seated(store: store);
      table.setAutopilot(1, on: true);
      final before = table.session.viewFor(const PlayerId(2));

      // When
      final restored = _factory(store).restore(store.records['ABCD']!)!;

      // Then
      expect(restored.seats[1].isAutopilot, isTrue);
      final after = restored.session.viewFor(const PlayerId(2));
      expect(after.isMyTurnToAct, before.isMyTurnToAct);
      expect(after.phase.runtimeType, before.phase.runtimeType);
    });
  });

  group('kept for a restart', () {
    test('a new table is saved at once, with its seed', () {
      // Given
      final store = _MemoryStore();

      // When
      _factory(store).create('ABCD', const CreateTableRequestDto(rounds: 1));

      // Then
      final request = store.records['ABCD']!['request']! as Map;
      expect(request['seed'], isA<int>());
    });

    test('the auto-play settings are saved with the table', () {
      // Given
      final store = _MemoryStore();

      // When
      _factory(store).create(
        'ABCD',
        const CreateTableRequestDto(rounds: 1, isAutoLayDown: false),
      );

      // Then
      final request = store.records['ABCD']!['request']! as Map;
      expect(request['autoLastTrick'], isTrue);
      expect(request['autoLayDown'], isFalse);
      expect(request['faceUp'], isFalse);
    });

    test('a restored table is where the saved one left off', () {
      // Given
      final store = _MemoryStore();
      final table = _table(store: store);
      final alice = table.join('Alice') as Joined;
      table.join('Bob');
      table.submit(1, const PassCommandDto(PlayerId(1)));

      // When
      final restored = _factory(store).restore(store.records['ABCD']!)!;

      // Then
      final view = restored.session.viewFor(const PlayerId(2));
      expect(view.isMyTurnToAct, isTrue);
      expect(view.hand, table.session.viewFor(const PlayerId(2)).hand);
      expect(restored.seatFor(alice.token), 0);
      expect(restored.seats.map((s) => s.name).take(2), ['Alice', 'Bob']);
    });

    test('a rejected command is not kept', () {
      // Given
      final store = _MemoryStore();
      final table = _table(store: store);

      // When
      final result = table.submit(3, const PassCommandDto(PlayerId(3)));

      // Then
      expect(result, isA<Rejected>());
      expect(store.records['ABCD']!['commands'], isNull);
    });

    test('a forgotten table is removed from the store', () {
      // Given
      final store = _MemoryStore();
      final table = _table(store: store);

      // When
      table.forget();

      // Then
      expect(store.records, isEmpty);
    });

    test('an unreadable record restores nothing', () {
      expect(_factory(_MemoryStore()).restore({'code': 'X'}), isNull);
    });
  });

  group('who is connected', () {
    test('a seat is connected while its connection is open', () {
      // Given
      final table = _table();
      table.join('Alice');
      void close() {}

      // When
      table.connect(0, close);

      // Then
      expect(table.seats.first.isConnected, isTrue);
      table.disconnect(0, close);
      expect(table.seats.first.isConnected, isFalse);
    });

    test('an old connection ending does not disconnect a newer one', () {
      // Given
      final table = _table();
      void first() {}
      void second() {}
      table.connect(0, first);
      table.connect(0, second);

      // When
      table.disconnect(0, first);

      // Then
      expect(table.seats.first.isConnected, isTrue);
    });

    test('seat changes are announced', () {
      // Given
      final table = _table();
      var changes = 0;
      table.seatChanges.listen((_) => changes++);

      // When
      table.join('Alice');
      table.connect(0, () {});

      // Then
      expect(changes, 2);
    });
  });

  group('seating a computer player', () {
    test('an empty seat can be filled, and the computer acts at once', () {
      // Given: seats 1-3 are AIs that pass, except seat 2, left empty.
      final table = _table(aiSeats: {1: AiKind.passive, 3: AiKind.passive});
      table.join('Alice');
      expect(table.session.viewFor(const PlayerId(2)).isMyTurnToAct, isTrue);

      // When
      final result = table.seatAi(0, 2);

      // Then
      expect(result, isA<Accepted>());
      expect(table.seats[2].kind, SeatKind.ai);
      expect(table.session.viewFor(const PlayerId(2)).isMyTurnToAct, isFalse);
    });

    test('a connected player cannot be replaced', () {
      // Given
      final table = _table();
      table.join('Alice');
      table.join('Bob');
      table.connect(1, () {});

      // When
      final result = table.seatAi(0, 1);

      // Then
      expect(result, isA<Rejected>());
      expect(table.seats[1].kind, SeatKind.human);
    });

    test('a replaced player can no longer reconnect to the seat', () {
      // Given
      final table = _table();
      table.join('Alice');
      final bob = table.join('Bob') as Joined;

      // When
      table.seatAi(0, 1);

      // Then
      expect(table.seatFor(bob.token), isNull);
    });

    test('a computer seated mid-game is restored after a restart', () {
      // Given
      final store = _MemoryStore();
      final table = _table(
        aiSeats: {1: AiKind.passive, 3: AiKind.passive},
        store: store,
      );
      table.join('Alice');
      table.seatAi(0, 2);

      // When
      final restored = _factory(store).restore(store.records['ABCD']!)!;

      // Then
      expect(restored.seats[2].kind, SeatKind.ai);
      expect(
        restored.session.viewFor(const PlayerId(0)).isMyTurnToAct,
        table.session.viewFor(const PlayerId(0)).isMyTurnToAct,
      );
    });

    test('there is no seat 7', () {
      expect(_table().seatAi(0, 7), isA<Rejected>());
    });
  });

  test('a table can be a set number of hands, and keeps it over a restart', () {
    // Given
    final store = _MemoryStore();
    final factory = _factory(store);
    factory.create(
      'DAY1',
      const CreateTableRequestDto(rounds: 1, seed: 7, handsPerGame: 1),
    );

    // When
    final restored = factory.restore(store.records['DAY1']!)!;

    // Then
    expect(restored.session.viewFor(PlayerId(0)).handsRemaining, 1);
  });

  group('a one-hand table', () {
    const allAi = {
      0: AiKind.rules,
      1: AiKind.rules,
      2: AiKind.rules,
      3: AiKind.rules,
    };

    test('knows each seat\'s final score once its game is over', () {
      // When
      final table = _factory(_MemoryStore()).create(
        'DONE',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 7,
          handsPerGame: 1,
          aiSeats: allAi,
        ),
      );

      // Then
      final scores = [for (var s = 0; s < 4; s++) table.finalScore(s)!];
      expect(scores.reduce((a, b) => a + b), 0);
    });

    test('has no final score while its game goes on', () {
      // When
      final table = _factory(_MemoryStore()).create(
        'GOES',
        const CreateTableRequestDto(rounds: 1, seed: 7, handsPerGame: 1),
      );

      // Then
      expect(table.finalScore(0), isNull);
    });

    test('asked to be kept until over, is kept while idle only until then', () {
      // When
      final unfinished = _factory(_MemoryStore()).create(
        'KEEP',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 7,
          handsPerGame: 1,
          isKeptUntilOver: true,
        ),
      );
      final finished = _factory(_MemoryStore()).create(
        'OVER',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 7,
          handsPerGame: 1,
          aiSeats: allAi,
          isKeptUntilOver: true,
        ),
      );
      final ordinary = _factory(_MemoryStore()).create(
        'PLAIN',
        const CreateTableRequestDto(rounds: 1, seed: 7, handsPerGame: 1),
      );

      // Then
      expect([unfinished, finished, ordinary].map((t) => t.isKeptWhileIdle), [
        true,
        false,
        false,
      ]);
    });

    test('says it is finished at once when its game is already over', () async {
      // Given
      final table = _factory(_MemoryStore()).create(
        'DONE',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 7,
          handsPerGame: 1,
          aiSeats: allAi,
        ),
      );

      // Then
      await expectLater(table.finished, completes);
    });

    test('says it is finished the moment its game ends', () async {
      // Given
      final table = _factory(_MemoryStore()).create(
        'LATER',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 7,
          handsPerGame: 1,
          aiSeats: {1: AiKind.rules, 2: AiKind.rules, 3: AiKind.rules},
        ),
      );
      var isFinished = false;
      unawaited(table.finished.then((_) => isFinished = true));
      await Future<void>.delayed(Duration.zero);
      final before = isFinished;
      table.join('Ann');

      // When
      table.setAutopilot(0, on: true);
      await Future<void>.delayed(Duration.zero);

      // Then
      expect(before, isFalse);
      expect(isFinished, isTrue);
    });

    test('lists each seat\'s own moves, in order, as the wire writes them', () {
      // Given
      final table = _factory(_MemoryStore()).create(
        'MOVES',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 7,
          handsPerGame: 1,
          aiSeats: allAi,
        ),
      );

      // When
      final moves = table.movesOf(2);

      // Then
      final codec = const ProtocolCodec();
      final commands = [
        for (final move in moves) codec.decodeCommand(move, const PlayerId(2)),
      ];
      expect(commands, everyElement(isNotNull));
      expect(
        commands.whereType<PlayCardCommandDto>().map((c) => c.playerId.value),
        everyElement(2),
      );
      expect(commands.whereType<PlayCardCommandDto>(), isNotEmpty);
    });

    test('kept until over stays so after a restart', () {
      // Given
      final store = _MemoryStore();
      _factory(store).create(
        'KEEP',
        const CreateTableRequestDto(
          rounds: 1,
          seed: 7,
          handsPerGame: 1,
          isKeptUntilOver: true,
        ),
      );

      // When
      final restored = _factory(store).restore(store.records['KEEP']!)!;

      // Then
      expect(restored.isKeptWhileIdle, isTrue);
    });
  });
}
