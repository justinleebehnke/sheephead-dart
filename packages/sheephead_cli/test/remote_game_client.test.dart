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

void main() {
  late StreamController<Object?> server;
  late List<Map<String, Object?>> sent;
  late RemoteGameClient client;

  setUp(() {
    server = StreamController<Object?>();
    sent = [];
    client = RemoteGameClient(
      server.stream,
      (text) => sent.add(jsonDecode(text) as Map<String, Object?>),
      _codec,
      firstView: _view(const PickPhaseViewDto()),
    );
  });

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
}
