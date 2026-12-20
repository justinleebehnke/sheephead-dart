import 'dart:async';

import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

/// One seat, connected or not, until the game is over.
class _FakeTable implements IGameTable {
  bool _isConnected = true;
  final _changes = StreamController<void>.broadcast(sync: true);
  final _finished = Completer<void>();

  @override
  List<SeatDto> get seats => [
    SeatDto(kind: SeatKind.human, name: 'You', isConnected: _isConnected),
  ];

  @override
  Stream<void> get seatChanges => _changes.stream;

  @override
  Future<void> get finished => _finished.future;

  void drop() {
    _isConnected = false;
    _changes.add(null);
  }

  void reconnect() {
    _isConnected = true;
    _changes.add(null);
  }

  Future<void> finish() async {
    _finished.complete();
    await Future<void>.delayed(Duration.zero);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Timers fired by hand: [elapse] runs every pending one.
class _FakeTimers implements ITurnTimers {
  final pending = <Duration, void Function()>{};

  @override
  void Function() after(Duration delay, void Function() fire) {
    pending[delay] = fire;
    return () => pending.remove(delay);
  }

  void elapse() {
    final due = [...pending.values];
    pending.clear();
    for (final fire in due) {
      fire();
    }
  }
}

void main() {
  const grace = Duration(minutes: 2);
  late _FakeTimers timers;
  late _FakeTable table;
  late int aways;

  setUp(() {
    timers = _FakeTimers();
    table = _FakeTable();
    aways = 0;
    GraceAwayWatch(timers, grace).watch(table, 0, () => aways++);
  });

  test('a player away for the grace is gone', () {
    // Given
    table.drop();

    // When
    timers.elapse();

    // Then
    expect(aways, 1);
  });

  test('a player back within the grace is not gone', () {
    // Given
    table.drop();

    // When
    table.reconnect();
    timers.elapse();

    // Then
    expect(aways, 0);
  });

  test('a connected player is not gone', () {
    // When
    timers.elapse();

    // Then
    expect(aways, 0);
  });

  test('once the game is over, leaving does not count', () async {
    // Given
    await table.finish();

    // When
    table.drop();
    timers.elapse();

    // Then
    expect(aways, 0);
  });

  test('a player gone, back, then gone again is gone again', () {
    // Given
    table.drop();
    timers.elapse();
    table.reconnect();

    // When
    table.drop();
    timers.elapse();

    // Then
    expect(aways, 2);
  });
}
