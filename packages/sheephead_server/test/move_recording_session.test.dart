import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_server/sheephead_server.dart';
import 'package:test/test.dart';

class _FakeSession implements IGameSession {
  CommandResultDto answer = const Accepted();
  final observers = <IGameObserver>[];

  /// Called during a submit, as the engine tells its watchers.
  void Function()? duringSubmit;

  @override
  CommandResultDto submit(CommandDto command) {
    final during = duringSubmit;
    duringSubmit = null;
    during?.call();
    return answer;
  }

  @override
  void addObserver(IGameObserver observer) => observers.add(observer);
  @override
  void removeObserver(IGameObserver observer) => observers.remove(observer);
  @override
  PlayerViewDto viewFor(PlayerId id) => throw UnimplementedError();
  @override
  PlayerViewDto spectatorView() => throw UnimplementedError();
}

void main() {
  late _FakeSession inner;
  late MoveRecordingSession session;

  setUp(() {
    inner = _FakeSession();
    session = MoveRecordingSession(inner, const ProtocolCodec());
  });

  test('every accepted move is noted, with whose it was', () {
    // When
    session.submit(const PickCommandDto(PlayerId(2)));

    // Then
    expect(session.moves, [
      {
        'seat': 2,
        'command': {'type': 'pick'},
      },
    ]);
  });

  test('a refused move is not', () {
    // Given
    inner.answer = const Rejected('Not your turn');

    // When
    session.submit(const PickCommandDto(PlayerId(2)));

    // Then
    expect(session.moves, isEmpty);
  });

  test('watching the game is passed through to the real one', () {
    // Given
    final observer = _Observer();

    // When
    session.addObserver(observer);

    // Then
    expect(inner.observers, [observer]);
  });

  test('a move is noted before anyone reacts to it, so replies come after '
      'it and a game\'s last move is there when it ends', () {
    // Given: a computer player replies while the engine takes the move.
    List<Map<String, Object?>>? seenDuring;
    inner.duringSubmit = () {
      seenDuring = session.moves;
      session.submit(const PassCommandDto(PlayerId(3)));
    };

    // When
    session.submit(const PickCommandDto(PlayerId(2)));

    // Then
    expect(seenDuring, hasLength(1));
    expect([for (final m in session.moves) m['seat']], [2, 3]);
  });
}

class _Observer implements IGameObserver {
  @override
  void onChanged() {}
}
