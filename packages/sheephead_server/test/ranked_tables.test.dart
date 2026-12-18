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
  @override
  int aiPoints(int seed, int seat) => seed % 10 - seat;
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

void main() {
  late _FakeRegistry registry;
  late MemoryRecordStore store;
  late _FakeLeaveWatch leaving;
  late RankedTables tables;

  RankedTables build() =>
      RankedTables(registry, store, _FakeScorer(), _FakeSeeds(), leaving);

  setUp(() {
    registry = _FakeRegistry();
    leaving = _FakeLeaveWatch();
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
}
