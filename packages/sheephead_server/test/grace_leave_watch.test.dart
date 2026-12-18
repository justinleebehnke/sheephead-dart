import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeTable implements IGameTable {
  _FakeTable({bool isConnected = true}) : _isConnected = isConnected;

  bool _isConnected;
  bool _isAutopilot = false;
  final _changes = StreamController<void>.broadcast(sync: true);
  final _finished = Completer<void>();

  @override
  List<SeatDto> get seats => [
    SeatDto(
      kind: SeatKind.human,
      name: 'You',
      isConnected: _isConnected,
      isAutopilot: _isAutopilot,
    ),
  ];

  @override
  Stream<void> get seatChanges => _changes.stream;

  @override
  Future<void> get finished => _finished.future;

  @override
  CommandResultDto setAutopilot(int seat, {required bool on}) {
    _isAutopilot = on;
    _changes.add(null);
    return const Accepted();
  }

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
  late GraceLeaveWatch watch;
  var lefts = 0;

  setUp(() {
    timers = _FakeTimers();
    watch = GraceLeaveWatch(timers, grace);
    lefts = 0;
  });

  test('a connected player is left alone', () {
    // Given
    final table = _FakeTable();

    // When
    watch.watch(table, 0, () => lefts++);
    timers.elapse();

    // Then
    expect((table.seats[0].isAutopilot, lefts), (false, 0));
  });

  test('a player away for the grace is handed to the computer, and has '
      'left', () {
    // Given
    final table = _FakeTable();
    watch.watch(table, 0, () => lefts++);
    table.drop();

    // When
    timers.elapse();

    // Then
    expect((table.seats[0].isAutopilot, lefts), (true, 1));
  });

  test('the grace is the one given', () {
    // Given
    final table = _FakeTable();
    watch.watch(table, 0, () => lefts++);

    // When
    table.drop();

    // Then
    expect(timers.pending.keys, [grace]);
  });

  test('a player back within the grace keeps their seat', () {
    // Given
    final table = _FakeTable();
    watch.watch(table, 0, () => lefts++);
    table.drop();

    // When
    table.reconnect();
    timers.elapse();

    // Then
    expect((table.seats[0].isAutopilot, lefts), (false, 0));
  });

  test('a player who never connects is handed over after the grace', () {
    // Given
    final table = _FakeTable(isConnected: false);

    // When
    watch.watch(table, 0, () => lefts++);
    timers.elapse();

    // Then
    expect((table.seats[0].isAutopilot, lefts), (true, 1));
  });

  test('a player who hands their seat to the computer has left at once', () {
    // Given
    final table = _FakeTable();
    watch.watch(table, 0, () => lefts++);

    // When
    table.setAutopilot(0, on: true);

    // Then
    expect(lefts, 1);
  });

  test('a player leaves only once, however often they step away', () {
    // Given
    final table = _FakeTable();
    watch.watch(table, 0, () => lefts++);
    table.setAutopilot(0, on: true);
    table.setAutopilot(0, on: false);

    // When
    table.setAutopilot(0, on: true);

    // Then
    expect(lefts, 1);
  });

  test('once the hand is over, dropping off is not leaving', () async {
    // Given
    final table = _FakeTable();
    watch.watch(table, 0, () => lefts++);
    await table.finish();

    // When
    table.drop();
    timers.elapse();

    // Then
    expect((table.seats[0].isAutopilot, lefts), (false, 0));
  });
}
