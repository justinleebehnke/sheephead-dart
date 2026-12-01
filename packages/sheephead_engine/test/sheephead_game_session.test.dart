import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/command_interpreter.interface.dart';
import 'package:sheephead_engine/src/event.dart';
import 'package:sheephead_engine/src/event_reducer.interface.dart';
import 'package:sheephead_engine/src/game_flow.interface.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/sheephead_game_session.dart';
import 'package:sheephead_engine/src/view_projector.interface.dart';
import 'package:test/test.dart';

/// The fakes model a toy game whose whole state is a counter kept in
/// `handsPlayed`: every event adds one. Odd counts are transient, so the
/// flow moves on from them by itself; even counts wait for a command.

class _FakeInterpreter implements ICommandInterpreter {
  String? refuseWith;

  @override
  Interpretation interpret(MasterGameState state, CommandDto command) {
    final reason = refuseWith;
    return reason == null
        ? const Outcome(TrickCollectedEvent())
        : Refusal(reason);
  }
}

class _FakeReducer implements IEventReducer {
  @override
  MasterGameState apply(MasterGameState state, Event event) =>
      MasterGameState(handsPlayed: state.handsPlayed + 1);
}

class _FakeFlow implements IGameFlow {
  @override
  Event? next(MasterGameState state) =>
      state.handsPlayed.isOdd ? const TrickCollectedEvent() : null;
}

/// Reports the counter as the viewer's own id, so tests can read it back.
class _FakeProjector implements IViewProjector {
  @override
  PlayerViewDto project(MasterGameState state, PlayerId viewer) =>
      PlayerViewDto(
        id: PlayerId(state.handsPlayed),
        hand: const [],
        opponents: const [],
        isMyTurnToAct: false,
        phase: const PickPhaseViewDto(),
      );

  /// Reports the counter plus 100, to tell a spectator's view apart.
  @override
  PlayerViewDto spectate(MasterGameState state) => PlayerViewDto(
    id: PlayerId(state.handsPlayed + 100),
    hand: const [],
    opponents: const [],
    isMyTurnToAct: false,
    phase: const PickPhaseViewDto(),
  );
}

class _Recorder implements IGameObserver {
  _Recorder(this._session, [this._onSeen]);

  final IGameSession _session;
  final void Function(int count)? _onSeen;
  final List<int> seen = [];

  @override
  void onChanged() {
    final count = _session.viewFor(const PlayerId(0)).id.value;
    seen.add(count);
    _onSeen?.call(count);
  }
}

class _Spectator implements IGameObserver {
  _Spectator(this._session, this.seen);
  final IGameSession _session;
  final List<int> seen;

  @override
  void onChanged() => seen.add(_session.spectatorView().id.value);
}

const _command = PassCommandDto(PlayerId(0));

void main() {
  late _FakeInterpreter interpreter;
  late SheepheadGameSession session;

  int count() => session.viewFor(const PlayerId(0)).id.value;

  setUp(() {
    interpreter = _FakeInterpreter();
    session = SheepheadGameSession(
      interpreter,
      _FakeReducer(),
      _FakeFlow(),
      _FakeProjector(),
    );
  });

  test('a new session is at rest and shows its starting state', () {
    expect(count(), 0);
  });

  test('an accepted command runs on to the next resting state', () {
    expect(session.submit(_command), isA<Accepted>());
    expect(count(), 2);
  });

  test('observers see every state passed through, in order', () {
    final recorder = _Recorder(session);
    session.addObserver(recorder);

    session.submit(_command);

    expect(recorder.seen, [1, 2]);
  });

  test('a spectator is shown the state being announced', () {
    final spectated = <int>[];
    session.addObserver(_Spectator(session, spectated));

    session.submit(_command);

    expect(spectated, [101, 102]);
  });

  test('a refused command is rejected with its reason', () {
    interpreter.refuseWith = 'no';

    final result = session.submit(_command);

    expect((result as Rejected).reason, 'no');
  });

  test('a refused command changes nothing and notifies nobody', () {
    final recorder = _Recorder(session);
    session.addObserver(recorder);
    interpreter.refuseWith = 'no';

    session.submit(_command);

    expect(count(), 0);
    expect(recorder.seen, isEmpty);
  });

  test('a removed observer is no longer notified', () {
    final recorder = _Recorder(session);
    session.addObserver(recorder);
    session.removeObserver(recorder);

    session.submit(_command);

    expect(recorder.seen, isEmpty);
  });

  test('a command submitted from inside a notification is queued behind '
      'it, so no observer misses or repeats a state', () {
    final late = _Recorder(session);
    final eager = _Recorder(session, (count) {
      if (count == 2) session.submit(_command);
    });
    session.addObserver(eager);
    session.addObserver(late);

    session.submit(_command);

    expect(eager.seen, [1, 2, 3, 4]);
    expect(late.seen, [1, 2, 3, 4]);
  });

  test('the session can announce again after a round of notifications', () {
    final recorder = _Recorder(session);
    session.addObserver(recorder);

    session.submit(_command);
    session.submit(_command);

    expect(recorder.seen, [1, 2, 3, 4]);
  });

  test('an observer may remove itself while being notified', () {
    late _Recorder once;
    once = _Recorder(session, (_) => session.removeObserver(once));
    final other = _Recorder(session);
    session.addObserver(once);
    session.addObserver(other);

    session.submit(_command);

    expect(once.seen, [1]);
    expect(other.seen, [1, 2]);
  });
}
