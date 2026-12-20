import 'package:sheephead_server/sheephead_server.dart';
import 'package:sheephead_server/src/autopilots.interface.dart';
import 'package:sheephead_server/src/turn_clock.dart';
import 'package:test/test.dart';

class _FakeTimers implements ITurnTimers {
  final pending = <(Duration, void Function())>[];
  var cancelled = 0;

  @override
  void Function() after(Duration delay, void Function() fire) {
    final entry = (delay, fire);
    pending.add(entry);
    return () {
      if (pending.remove(entry)) cancelled++;
    };
  }

  void fireAll() {
    for (final (_, fire) in List.of(pending)) {
      pending.removeWhere((e) => e.$2 == fire);
      fire();
    }
  }
}

class _FakeClock implements IClock {
  DateTime time = DateTime.utc(2026);

  @override
  DateTime now() => time;
}

class _FakeAutopilots implements IAutopilots {
  final playedOnce = <int>[];

  @override
  void playOnce(int seat) => playedOnce.add(seat);

  @override
  void engage(int seat) {}

  @override
  void resume(int seat) {}

  @override
  void release(int seat) {}

  @override
  bool isEngaged(int seat) => false;
}

void main() {
  late _FakeTimers timers;
  late _FakeClock clock;
  late _FakeAutopilots autopilots;
  late TurnClock turnClock;

  setUp(() {
    timers = _FakeTimers();
    clock = _FakeClock();
    autopilots = _FakeAutopilots();
    turnClock = TurnClock(
      timers,
      clock,
      AutopilotTurnExpiry(autopilots),
      seconds: 15,
    );
  });

  test('a timed decision gets the table\'s seconds', () {
    // When
    turnClock.rest(2);

    // Then
    expect(timers.pending.single.$1, const Duration(seconds: 15));
    expect(turnClock.state!.seat, 2);
    expect(turnClock.state!.secondsLeft, 15);
    expect(turnClock.state!.canExtend, isTrue);
  });

  test('the seconds left count down', () {
    // Given
    turnClock.rest(2);

    // When
    clock.time = clock.time.add(const Duration(seconds: 4));

    // Then
    expect(turnClock.state!.secondsLeft, 11);
  });

  test('past the deadline, no time is left (never less than none)', () {
    // Given
    turnClock.rest(2);

    // When
    clock.time = clock.time.add(const Duration(seconds: 20));

    // Then
    expect(turnClock.state!.secondsLeft, 0);
  });

  test('when time runs out the computer makes that one move', () {
    // Given
    turnClock.rest(2);

    // When
    timers.fireAll();

    // Then
    expect(autopilots.playedOnce, [2]);
  });

  test('a new decision replaces the old timer', () {
    // Given
    turnClock.rest(2);

    // When
    turnClock.rest(3);

    // Then
    expect(timers.cancelled, 1);
    expect(timers.pending, hasLength(1));
    expect(turnClock.state!.seat, 3);
  });

  test('nothing is timed when nobody timed has to act', () {
    // Given
    turnClock.rest(2);

    // When
    turnClock.rest(null);

    // Then
    expect(timers.pending, isEmpty);
    expect(turnClock.state, isNull);
  });

  group('more time', () {
    test('gives the player a minute, once', () {
      // Given
      turnClock.rest(2);

      // When
      final first = turnClock.extend(2);

      // Then
      expect(first, isTrue);
      expect(timers.pending.single.$1, const Duration(seconds: 60));
      expect(turnClock.state!.canExtend, isFalse);
      expect(turnClock.extend(2), isFalse);
    });

    test('is only for the player whose turn it is', () {
      // Given
      turnClock.rest(2);

      // When
      final extended = turnClock.extend(1);

      // Then
      expect(extended, isFalse);
    });

    test('is offered afresh on the next decision', () {
      // Given
      turnClock.rest(2);
      turnClock.extend(2);

      // When
      turnClock.rest(3);

      // Then
      expect(turnClock.state!.canExtend, isTrue);
    });
  });
}
