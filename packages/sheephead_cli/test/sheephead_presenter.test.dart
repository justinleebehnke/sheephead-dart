import 'dart:async';

import 'package:sheephead_cli/sheephead_cli.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

PlayerViewDto _view(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: const [],
  isMyTurnToAct: true,
  phase: phase,
);

const _pick = PickPhaseViewDto();
const _play = TrickPlayPhaseViewDto();
const _handResult = HandResultPhaseViewDto(results: []);
const _trickResult = TrickResultPhaseViewDto(
  cardPlayed: Card(Suit.clubs, Rank.ace),
  trickWinnerId: PlayerId(1),
);

void main() {
  late _FakeSession session;
  late _FakeFrame frame;
  late _FakePhases phases;
  late _FakeAdvisor advisor;
  late List<String> screens;

  setUp(() {
    session = _FakeSession();
    frame = _FakeFrame();
    phases = _FakePhases();
    advisor = _FakeAdvisor();
    screens = [];
  });

  Future<SheepheadPresenter> start() async {
    final presenter = SheepheadPresenter(session, frame, phases, advisor);
    presenter.display.listen(screens.add);
    await Future<void>.delayed(Duration.zero);
    return presenter;
  }

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  /// Simulates the engine moving through [phases], one snapshot each.
  void engineShows(List<PhaseViewDto> shown) {
    for (final phase in shown) {
      session.view = _view(phase);
      session.notify();
    }
  }

  group('on construction', () {
    test('shows the current view, without an error', () async {
      await start();
      expect(screens, ['Pick']);
      expect(frame.lastError, isNull);
    });

    test('observes the session', () async {
      final presenter = await start();
      expect(session.observers, contains(presenter));
    });
  });

  group('decision snapshots', () {
    test('are shown as they arrive', () async {
      await start();
      engineShows([_play, _play]);
      await settle();
      expect(screens, ['Pick', 'TrickPlay', 'TrickPlay']);
    });
  });

  group('result frames', () {
    test('are held on screen; what follows waits for Enter', () async {
      await start();
      engineShows([_trickResult, _play]);
      await settle();
      expect(screens.last, 'TrickResult');
    });

    test('Enter moves on to the newest snapshot', () async {
      final presenter = await start();
      engineShows([_trickResult, _play, _play]);
      await settle();
      phases.result = const Advance();

      presenter.submitLine('');
      await settle();
      expect(screens, ['Pick', 'TrickResult', 'TrickPlay']);
    });

    test('Enter stops at the next result frame in the buffer', () async {
      final presenter = await start();
      engineShows([_trickResult, _play, _handResult, _pick]);
      await settle();
      phases.result = const Advance();

      presenter.submitLine('');
      await settle();
      expect(screens.last, 'HandResult');

      presenter.submitLine('');
      await settle();
      expect(screens.last, 'Pick');
    });

    test('Enter with nothing buffered shows the same view again', () async {
      final presenter = await start();
      phases.result = const Advance();

      presenter.submitLine('');
      await settle();
      expect(screens, ['Pick', 'Pick']);
    });
  });

  group('input', () {
    test('unrecognized input shows an error and submits nothing', () async {
      final presenter = await start();
      presenter.submitLine('garbage');
      await settle();
      expect(frame.lastError, 'Unrecognized input: "garbage"');
      expect(session.submitted, isEmpty);
    });

    test('a rejected command shows the reason', () async {
      final presenter = await start();
      phases.result = const Submit(PassCommandDto(PlayerId(0)));
      session.result = const Rejected('invalid play');

      presenter.submitLine('n');
      await settle();
      expect(session.submitted, hasLength(1));
      expect(frame.lastError, 'invalid play');
    });

    test('an accepted command draws nothing itself; the engine\'s '
        'snapshots do', () async {
      final presenter = await start();
      phases.result = const Submit(PassCommandDto(PlayerId(0)));

      presenter.submitLine('n');
      await settle();
      expect(screens, ['Pick']);
    });

    test('quit stops observing and closes the display', () async {
      final presenter = SheepheadPresenter(session, frame, phases, advisor);
      final closed = Completer<void>();
      presenter.display.listen((_) {}, onDone: closed.complete);
      phases.result = const Quit();

      presenter.submitLine('');
      await closed.future;
      expect(session.observers, isNot(contains(presenter)));
    });
  });

  test('a rejection arriving after the player quit is ignored', () async {
    final presenter = await start();
    phases.result = const Submit(PassCommandDto(PlayerId(0)));
    session.result = const Rejected('too late');

    presenter.submitLine('n');
    presenter.dispose();
    await settle();

    expect(screens, ['Pick']);
  });

  group('hints', () {
    test('"?" shows the advice and its reasons', () async {
      final presenter = await start();
      advisor.advice = const AdviceDto(
        command: PassCommandDto(PlayerId(0)),
        summary: 'Pass',
        reasons: ['Too weak.'],
      );

      presenter.submitLine('?');
      await settle();
      expect(frame.lastError, 'Hint: Pass.\nToo weak.');
      expect(session.submitted, isEmpty);
    });

    test('says so when there is nothing to decide', () async {
      final presenter = await start();
      presenter.submitLine(' ? ');
      await settle();
      expect(frame.lastError, contains('No hint'));
    });
  });
}

class _FakeSession implements IGameClient {
  @override
  PlayerViewDto view = _view(_pick);
  CommandResultDto result = const Accepted();
  final submitted = <CommandDto>[];
  final observers = <IGameObserver>[];

  @override
  void addObserver(IGameObserver observer) => observers.add(observer);

  @override
  void removeObserver(IGameObserver observer) => observers.remove(observer);

  @override
  Future<CommandResultDto> submit(CommandDto command) async {
    submitted.add(command);
    return result;
  }

  void notify() {
    for (final o in List.of(observers)) {
      o.onChanged();
    }
  }
}

/// Each screen's content is the name of the phase it was built for.
class _FakePhases implements IGamePhaseFactory {
  ParseResult result = const Unrecognized();

  @override
  IGamePhase create(PlayerViewDto view) => _FakePhase(this);
}

class _FakePhase implements IGamePhase {
  _FakePhase(this._factory);

  final _FakePhases _factory;

  @override
  String buildContent(PlayerViewDto view) =>
      view.phase.runtimeType.toString().replaceAll('PhaseViewDto', '');

  @override
  ParseResult interpret(String input) => _factory.result;
}

class _FakeFrame implements IScreenFrame {
  String? lastError;

  @override
  String render({required String content, String? error}) {
    lastError = error;
    return content;
  }
}

class _FakeAdvisor implements IAdvisor {
  AdviceDto? advice;

  @override
  AdviceDto? advise(PlayerViewDto view) => advice;
}
