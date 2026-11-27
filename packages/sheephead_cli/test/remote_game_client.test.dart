import 'dart:async';
import 'dart:convert';

import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:test/test.dart';

const _codec = ProtocolCodec();

PlayerViewDto _view(PhaseViewDto phase, {bool isMyTurn = false}) =>
    PlayerViewDto(
      id: const PlayerId(2),
      hand: const [],
      opponents: const [],
      isMyTurnToAct: isMyTurn,
      phase: phase,
    );

class _Recorder implements IGameObserver {
  _Recorder(this._client);
  final IGameClient _client;
  final seen = <PlayerViewDto>[];

  @override
  void onChanged() => seen.add(_client.view);
}

class _FakeSocket implements IGameSocket {
  final server = StreamController<Object?>();
  final sent = <Map<String, Object?>>[];

  @override
  Stream<Object?> get messages => server.stream;

  @override
  void send(String message) =>
      sent.add(jsonDecode(message) as Map<String, Object?>);
}

/// Hands out the queued sockets one by one; fails while the queue is empty.
class _FakeConnector implements ISocketConnector {
  final queue = <_FakeSocket>[];
  int attempts = 0;

  @override
  Future<IGameSocket> connect() async {
    attempts++;
    if (queue.isEmpty) throw StateError('server down');
    return queue.removeAt(0);
  }
}

void main() {
  late _FakeSocket socket;
  late _FakeConnector connector;
  late StreamController<Object?> server;
  late List<Map<String, Object?>> sent;
  late RemoteGameClient client;

  setUp(() {
    socket = _FakeSocket();
    connector = _FakeConnector();
    server = socket.server;
    sent = socket.sent;
    client = RemoteGameClient(
      socket,
      connector,
      _codec,
      firstView: _view(const PickPhaseViewDto()),
      retryDelay: Duration.zero,
    );
  });

  tearDown(() => client.close());

  void push(Map<String, Object?> message) => server.add(jsonEncode(message));

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('starts with the view the server greeted it with', () {
    expect(client.view.phase, isA<PickPhaseViewDto>());
  });

  test('each pushed view is announced, in order', () async {
    final recorder = _Recorder(client);
    client.addObserver(recorder);

    push({
      'type': 'view',
      'view': _codec.encodeView(_view(const StealPhaseViewDto())),
    });
    push({
      'type': 'view',
      'view': _codec.encodeView(_view(const TrickPlayPhaseViewDto())),
    });
    await settle();

    expect(recorder.seen.map((v) => v.phase.runtimeType), [
      StealPhaseViewDto,
      TrickPlayPhaseViewDto,
    ]);
  });

  test('a removed observer hears nothing more', () async {
    final recorder = _Recorder(client);
    client.addObserver(recorder);
    client.removeObserver(recorder);

    push({
      'type': 'view',
      'view': _codec.encodeView(_view(const StealPhaseViewDto())),
    });
    await settle();

    expect(recorder.seen, isEmpty);
  });

  test('a command is sent with an id, without naming a player', () {
    client.submit(const PickCommandDto(PlayerId(2)));
    client.submit(const PassCommandDto(PlayerId(2)));

    expect(sent, [
      {
        'type': 'command',
        'id': 1,
        'command': {'type': 'pick'},
      },
      {
        'type': 'command',
        'id': 2,
        'command': {'type': 'pass'},
      },
    ]);
  });

  test('each command is answered by the result with its id', () async {
    final first = client.submit(const PickCommandDto(PlayerId(2)));
    final second = client.submit(const PassCommandDto(PlayerId(2)));

    push({
      'type': 'result',
      'id': 2,
      'result': {'type': 'accepted'},
    });
    push({
      'type': 'result',
      'id': 1,
      'result': {'type': 'rejected', 'reason': 'no'},
    });

    expect(await second, isA<Accepted>());
    expect(((await first) as Rejected).reason, 'no');
  });

  test('a server error about a command rejects it with the message', () async {
    final answer = client.submit(const PickCommandDto(PlayerId(2)));

    push({'type': 'error', 'id': 1, 'message': 'Unrecognized command.'});

    expect(((await answer) as Rejected).reason, 'Unrecognized command.');
  });

  test('a pushed seat list is kept and announced', () async {
    // Given
    var changes = 0;
    client.seatChanges.listen((_) => changes++);

    // When
    push({
      'type': 'seats',
      'seats': _codec.encodeSeats(const [
        TableSeatDto(
          seat: 1,
          kind: TableSeatKind.human,
          name: 'Bob',
          isConnected: false,
        ),
      ]),
    });
    await settle();

    // Then
    expect(client.seats.single.name, 'Bob');
    expect(changes, 1);
  });

  test(
    'asking for a computer player sends the seat, and is answered',
    () async {
      // Given
      final answer = client.seatAi(3);

      // When
      push({
        'type': 'result',
        'id': sent.single['id'],
        'result': {'type': 'accepted'},
      });

      // Then
      expect(sent.single['type'], 'seatAi');
      expect(sent.single['seat'], 3);
      expect(await answer, isA<Accepted>());
    },
  );

  test('unreadable messages are ignored', () async {
    final recorder = _Recorder(client);
    client.addObserver(recorder);

    server.add('{not json');
    push({
      'type': 'view',
      'view': {'nonsense': true},
    });
    push({
      'type': 'result',
      'id': 99,
      'result': {'type': 'accepted'},
    });
    await settle();

    expect(recorder.seen, isEmpty);
    expect(client.view.phase, isA<PickPhaseViewDto>());
  });

  group('when the connection drops', () {
    test(
      'a command awaiting its answer is told the connection was lost',
      () async {
        final answer = client.submit(const PickCommandDto(PlayerId(2)));

        await server.close();

        expect(
          ((await answer) as Rejected).reason,
          contains('Connection lost'),
        );
      },
    );

    test('a command sent while disconnected is refused at once', () async {
      await server.close();
      await settle();

      final answer = await client.submit(const PickCommandDto(PlayerId(2)));

      expect((answer as Rejected).reason, contains('Reconnecting'));
    });

    test('it keeps trying until the server is back, then carries on', () async {
      final recorder = _Recorder(client);
      client.addObserver(recorder);
      await server.close();
      for (var i = 0; i < 5; i++) {
        await settle();
      }
      final next = _FakeSocket();
      connector.queue.add(next);
      while (connector.queue.isNotEmpty) {
        await settle();
      }

      next.server.add(
        jsonEncode({
          'type': 'view',
          'view': _codec.encodeView(
            _view(const BuryPhaseViewDto(isChopAllowed: true)),
          ),
        }),
      );
      await settle();
      client.submit(const PassCommandDto(PlayerId(2)));

      expect(connector.attempts, greaterThan(1));
      expect(recorder.seen.single.phase, isA<BuryPhaseViewDto>());
      expect(next.sent.single['command'], {'type': 'pass'});
    });

    test('a closed client stops trying', () async {
      client.close();
      await server.close();
      for (var i = 0; i < 5; i++) {
        await settle();
      }
      expect(connector.attempts, lessThanOrEqualTo(1));
    });
  });
}
