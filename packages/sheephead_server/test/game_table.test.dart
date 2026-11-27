import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _CountingTokens implements ITokenSource {
  int _next = 0;

  @override
  String token() => 'token-${_next++}';

  @override
  String tableCode() => 'CODE${_next++}';
}

IGameTable _table({Map<int, AiKind> aiSeats = const {}}) => TableFactory(
  const EngineFactory(),
  const AiFactory(),
  _CountingTokens(),
).create('ABCD', CreateTableRequestDto(rounds: 1, seed: 1, aiSeats: aiSeats));

void main() {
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
}
