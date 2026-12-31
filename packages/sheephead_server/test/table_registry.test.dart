import 'dart:async';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeClock implements IClock {
  DateTime time = DateTime.utc(2026);

  @override
  DateTime now() => time;
}

class _FakeTable implements IGameTable {
  _FakeTable(this.code, {this.isKeptWhileIdle = false});

  @override
  final String code;

  @override
  final bool isKeptWhileIdle;
  @override
  bool get isHumanOnly => false;
  @override
  bool get isEndedEarly => false;
  @override
  void endEarly() {}
  @override
  List<int> get runningTotals => const [];
  @override
  bool get isHandUnderway => false;
  @override
  Stream<int> get stalled => const Stream.empty();

  @override
  int? finalScore(int seat) => null;

  @override
  Future<void> get finished => Completer<void>().future;

  @override
  HandReviewDto? reviewHand(int number) => null;

  @override
  List<Object?> movesOf(int seat) => const [];

  @override
  IGameSession get session => throw UnimplementedError();

  @override
  List<SeatDto> get seats => const [];

  @override
  JoinResult join(String name) => const TableFull();

  @override
  int? seatFor(String token) => null;

  @override
  void connect(int seat, void Function() close) {}

  @override
  CommandResultDto submit(int seat, CommandDto command) => const Accepted();

  @override
  Stream<void> get seatChanges => const Stream.empty();

  @override
  void disconnect(int seat, void Function() close) {}

  @override
  CommandResultDto seatAi(int bySeat, int seat) => const Accepted();

  @override
  CommandResultDto setAutopilot(int seat, {required bool on}) =>
      const Accepted();

  @override
  TurnClockDto? get turnClock => null;

  @override
  Stream<void> get turnClockChanges => const Stream.empty();

  @override
  CommandResultDto extendTurn(int seat) => const Accepted();

  @override
  List<String> get observers => const [];

  @override
  ObserveResult observe(String name) => const ObservingNotAllowed();

  @override
  String? observerFor(String token) => null;

  @override
  void connectObserver(String token, void Function() close) {}

  @override
  void disconnectObserver(String token, void Function() close) {}

  bool isForgotten = false;

  @override
  void forget() => isForgotten = true;
}

class _FakeTables implements ITableFactory {
  @override
  IGameTable create(String code, CreateTableRequestDto request) =>
      _FakeTable(code, isKeptWhileIdle: request.isKeptUntilOver);

  @override
  IGameTable? restore(Map<String, Object?> record) => null;
}

class _CountingCodes implements ITokenSource {
  int _next = 0;

  @override
  String tableCode() => 'T${_next++}';

  @override
  String token() => 'token';
}

void main() {
  const request = CreateTableRequestDto(rounds: 1);
  late _FakeClock clock;
  late TableRegistry registry;

  setUp(() {
    clock = _FakeClock();
    registry = TableRegistry(
      _FakeTables(),
      _CountingCodes(),
      clock,
      idleLimit: const Duration(hours: 6),
      maxTables: 3,
    );
  });

  test('finds an open table by its code, in any case', () {
    final table = (registry.open(request) as Opened).table;
    expect(registry.find(table.code.toLowerCase()), same(table));
  });

  test('forgets a table nobody has touched for longer than the limit', () {
    final code = (registry.open(request) as Opened).table.code;
    clock.time = clock.time.add(const Duration(hours: 6, minutes: 1));

    expect(registry.find(code), isNull);
  });

  test('using a table keeps it alive', () {
    final code = (registry.open(request) as Opened).table.code;
    for (var i = 0; i < 4; i++) {
      clock.time = clock.time.add(const Duration(hours: 5));
      expect(registry.find(code), isNotNull, reason: 'after ${5 * (i + 1)}h');
    }
  });

  test('refuses a new table once the limit is reached', () {
    for (var i = 0; i < 3; i++) {
      expect(registry.open(request), isA<Opened>());
    }
    expect(registry.open(request), isA<TooManyTables>());
  });

  test('idle tables make room for new ones', () {
    for (var i = 0; i < 3; i++) {
      registry.open(request);
    }
    clock.time = clock.time.add(const Duration(hours: 7));

    expect(registry.open(request), isA<Opened>());
  });

  test('a forgotten table forgets what was kept about it', () {
    final table = (registry.open(request) as Opened).table as _FakeTable;
    clock.time = clock.time.add(const Duration(hours: 7));

    registry.find(table.code);

    expect(table.isForgotten, isTrue);
  });

  test('an adopted table can be found by its code', () {
    final table = _FakeTable('OLD1');

    registry.adopt(table);

    expect(registry.find('old1'), same(table));
  });

  test('a table kept while idle is not forgotten', () {
    // Given
    final code =
        (registry.open(
                  const CreateTableRequestDto(rounds: 1, isKeptUntilOver: true),
                )
                as Opened)
            .table
            .code;

    // When
    clock.time = clock.time.add(const Duration(days: 3));

    // Then
    expect(registry.find(code), isNotNull);
  });
}
