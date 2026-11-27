@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';

PlayerViewDto _view(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: const [],
  isMyTurnToAct: true,
  phase: phase,
);

const _trickResult = TrickResultPhaseViewDto(
  cardPlayed: Card(Suit.clubs, Rank.ace),
  trickWinnerId: PlayerId(1),
);

class _FakeClient implements IGameClient {
  final _views = StreamController<PlayerViewDto>.broadcast(sync: true);
  final status_ = StreamController<String?>.broadcast(sync: true);
  CommandResultDto answer = const Accepted();
  final submitted = <CommandDto>[];
  bool closed = false;

  @override
  PlayerViewDto view = _view(const PickPhaseViewDto());

  @override
  Stream<PlayerViewDto> get views => _views.stream;

  @override
  Stream<String?> get status => status_.stream;

  void show(PhaseViewDto phase) => _views.add(view = _view(phase));

  @override
  Future<CommandResultDto> submit(CommandDto command) async {
    submitted.add(command);
    return answer;
  }

  final seats_ = StreamController<List<TableSeatDto>>.broadcast(sync: true);
  final seatAiRequests = <int>[];

  @override
  Stream<List<TableSeatDto>> get seats => seats_.stream;

  @override
  Future<CommandResultDto> seatAi(int seat) async {
    seatAiRequests.add(seat);
    return const Accepted();
  }

  @override
  void close() => closed = true;
}

PlayerViewDto _waitingOn(int seat) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: [
    for (var id = 1; id < 4; id++)
      SeatedPlayer(
        id: PlayerId(id),
        seat: RelativeSeat.left,
        isPassed: false,
        isDealer: false,
        isPicker: false,
        isGoingAlone: false,
        isToAct: id == seat,
      ),
  ],
  isMyTurnToAct: false,
  phase: const PickPhaseViewDto(),
);

class _FakeAdvisor implements IAdvisor {
  AdviceDto? advice;

  @override
  AdviceDto? advise(PlayerViewDto view) => advice;
}

void main() {
  late _FakeClient client;
  late _FakeAdvisor advisor;
  late TableController controller;

  setUp(() {
    client = _FakeClient();
    advisor = _FakeAdvisor();
    controller = TableController(client, advisor);
  });

  test('starts on the client\'s current view', () {
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  test('decision snapshots are shown as they arrive', () {
    client.show(const TrickPlayPhaseViewDto());
    expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
  });

  test('a result frame is held until the player proceeds', () {
    client.show(_trickResult);
    client.show(const TrickPlayPhaseViewDto());

    expect(controller.view.phase, isA<TrickResultPhaseViewDto>());
    expect(controller.isHolding, isTrue);

    controller.proceed();
    expect(controller.view.phase, isA<TrickPlayPhaseViewDto>());
  });

  test('a Leaster result is held until the player proceeds', () {
    client.show(const LeasterResultPhaseViewDto(results: [], blind: []));
    client.show(const PickPhaseViewDto());

    expect(controller.view.phase, isA<LeasterResultPhaseViewDto>());
    controller.proceed();
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  test('proceeding stops at the next buffered result frame', () {
    client.show(_trickResult);
    client.show(const HandResultPhaseViewDto(results: []));
    client.show(const PickPhaseViewDto());

    controller.proceed();
    expect(controller.view.phase, isA<HandResultPhaseViewDto>());
    controller.proceed();
    expect(controller.view.phase, isA<PickPhaseViewDto>());
  });

  test('a refusal is shown, and cleared by the next action', () async {
    client.answer = const Rejected('Must follow suit');
    await controller.act(const PassCommandDto(PlayerId(0)));
    expect(controller.message, 'Must follow suit');

    client.answer = const Accepted();
    await controller.act(const PassCommandDto(PlayerId(0)));
    expect(controller.message, isNull);
  });

  test('a hint shows the advice and its reasons', () {
    advisor.advice = const AdviceDto(
      command: PassCommandDto(PlayerId(0)),
      summary: 'Pass',
      reasons: ['Too weak.'],
    );
    controller.hint();
    expect(controller.message, 'Hint: Pass. Too weak.');
  });

  test('cards chosen for the bury toggle, and clear when the bury is over', () {
    const qc = Card(Suit.clubs, Rank.queen);
    client.show(const BuryPhaseViewDto(isChopAllowed: true));
    controller.toggleBury(qc);
    expect(controller.burySelection, {qc});
    controller.toggleBury(qc);
    expect(controller.burySelection, isEmpty);

    controller.toggleBury(qc);
    client.show(const TrickPlayPhaseViewDto());
    expect(controller.burySelection, isEmpty);
  });

  test('connection problems are shown and cleared', () {
    client.status_.add('Connection lost — reconnecting…');
    expect(controller.connection, contains('reconnecting'));
    client.status_.add(null);
    expect(controller.connection, isNull);
  });

  test('disposing closes the client', () {
    controller.dispose();
    expect(client.closed, isTrue);
  });

  group('waiting for others', () {
    test('an empty seat being waited on can be given to a computer', () {
      // Given
      client.view = _waitingOn(3);
      client.seats_.add(const [
        TableSeatDto(
          seat: 3,
          kind: TableSeatKind.open,
          name: '',
          isConnected: false,
        ),
      ]);

      // When
      final waiting = controller.waiting!;

      // Then
      expect(waiting.text, contains('nobody has joined'));
      expect(waiting.openSeat, 3);
    });

    test('a connected player is waited for, not replaced', () {
      // Given
      client.view = _waitingOn(2);
      client.seats_.add(const [
        TableSeatDto(
          seat: 2,
          kind: TableSeatKind.human,
          name: 'Bob',
          isConnected: true,
        ),
      ]);

      // When
      final waiting = controller.waiting!;

      // Then
      expect(waiting.text, 'Waiting for Bob (Player 2)…');
      expect(waiting.openSeat, isNull);
    });

    test('seating a computer asks the server', () async {
      await controller.seatComputer(3);

      expect(client.seatAiRequests, [3]);
    });
  });
}
