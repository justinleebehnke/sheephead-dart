import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/second_look.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';
import 'package:sheephead_web/src/table_screen.dart';

const _me = PlayerId(0);
const _king = Card(Suit.clubs, Rank.king);
const _nine = Card(Suit.clubs, Rank.nine);

PlayerViewDto _view({
  PhaseViewDto phase = const TrickPlayPhaseViewDto(
    leadSuit: null,
    trick: [],
    legalCards: [_king, _nine],
  ),
}) => PlayerViewDto(
  id: _me,
  hand: const [_king, _nine],
  opponents: [
    for (var i = 1; i <= 3; i++)
      SeatedPlayer(
        id: PlayerId(i),
        seat: RelativeSeat.values[i - 1],
        isPassed: false,
        isDealer: false,
        isPicker: i == 1,
        isGoingAlone: false,
      ),
  ],
  isMyTurnToAct: true,
  phase: phase,
);

class _Advises implements IAdvisor {
  const _Advises(this.command);
  final CommandDto? command;
  @override
  AdviceDto? advise(PlayerViewDto view) => switch (command) {
    null => null,
    final c => AdviceDto(command: c, summary: 'Do that', reasons: const []),
  };
}

class _AlwaysStrays implements ISecondLook {
  @override
  bool strays(CommandDto move, PlayerViewDto view) => true;
}

class _Client implements IGameClient {
  final snapshots = StreamController<PlayerViewDto>.broadcast();
  final submitted = <CommandDto>[];
  @override
  PlayerViewDto view = _view();
  @override
  Stream<PlayerViewDto> get views => snapshots.stream;
  @override
  Stream<String?> get status => const Stream.empty();
  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();
  @override
  Stream<List<String>> get observers => const Stream.empty();
  @override
  Future<CommandResultDto> submit(CommandDto command) async {
    submitted.add(command);
    return const Accepted();
  }

  @override
  Future<CommandResultDto> seatAi(int seat) async => const Accepted();
  @override
  Future<CommandResultDto> setAutopilot({required bool on}) async =>
      const Accepted();
  @override
  Stream<TurnClockDto?> get turnClock => const Stream.empty();
  @override
  Future<CommandResultDto> askMoreTime() async => const Accepted();
  @override
  void close() {}
}

PlayCardCommandDto _play(Card card) =>
    PlayCardCommandDto(playerId: _me, card: card);

/// Finds the king best, once [enough] steps are done.
class _Thought implements IThought {
  _Thought(this.enough);
  final int enough;
  int steps = 0;

  @override
  void step() => steps++;

  @override
  int get dealsTried => steps >= enough ? 100 : 0;

  @override
  AdviceDto? get advice => steps >= enough
      ? AdviceDto(
          command: _play(_king),
          summary: 'Play the K♣',
          reasons: const ['Tried 100 ways.'],
        )
      : null;
}

class _Thinker implements IThinker {
  _Thinker({this.enough = 3, this.areEqual = false});
  final int enough;
  final bool areEqual;

  @override
  IThought? begin(PlayerViewDto view) => areEqual ? null : _Thought(enough);
}

TableController _controller(
  _Client client, {
  IThinker? thinker,
  bool areHelpsAllowed = true,
  Duration thinkFor = const Duration(seconds: 5),
}) => TableController(
  client,
  _Advises(_play(_nine)),
  timeScale: 0,
  secondLook: _AlwaysStrays(),
  thinker: thinker ?? _Thinker(),
  thinkFor: thinkFor,
  areHelpsAllowed: areHelpsAllowed,
);

void main() {
  test('is offered beside a hint, not before it', () {
    // Given
    final controller = _controller(_Client());
    final before = controller.canThinkHarder;

    // When
    controller.hint();

    // Then
    expect((before, controller.canThinkHarder), (false, true));
  });

  test('is never offered where no hints are allowed', () {
    // Given
    final controller = _controller(_Client(), areHelpsAllowed: false);

    // When
    controller.hint();

    // Then
    expect(controller.canThinkHarder, isFalse);
  });

  test('is offered for card play only', () {
    // Given
    final client = _Client()..view = _view(phase: const PickPhaseViewDto());
    final controller = _controller(client);

    // When
    controller.hint();

    // Then
    expect(controller.canThinkHarder, isFalse);
  });

  test('says what it found', () async {
    // Given
    final controller = _controller(_Client())..hint();

    // When
    await controller.thinkHarder();

    // Then
    expect(controller.message, 'Play the K♣. Tried 100 ways.');
    expect(controller.isThinking, isFalse);
  });

  test('says so when the cards are equal', () async {
    // Given
    final controller = _controller(_Client(), thinker: _Thinker(areEqual: true))
      ..hint();

    // When
    await controller.thinkHarder();

    // Then
    expect(controller.message, contains('equal'));
  });

  test('gives up when its time is over without an answer', () async {
    // Given
    final controller = _controller(
      _Client(),
      thinker: _Thinker(enough: 1 << 50),
      thinkFor: const Duration(milliseconds: 30),
    )..hint();

    // When
    await controller.thinkHarder();

    // Then
    expect(controller.message, contains('took too long'));
  });

  test('stops when the player plays meanwhile', () async {
    // Given
    final client = _Client();
    final controller = _controller(client, thinker: _Thinker(enough: 1 << 50))
      ..hint();

    // When
    final thinking = controller.thinkHarder();
    await controller.act(_play(_nine));
    await thinking;

    // Then
    expect(client.submitted, hasLength(1));
    expect((controller.isThinking, controller.message), (false, null));
  });

  test('stops when the game moves on', () async {
    // Given
    final client = _Client();
    final controller = _controller(client, thinker: _Thinker(enough: 1 << 50))
      ..hint();

    // When
    final thinking = controller.thinkHarder();
    client.snapshots.add(_view(phase: const PickPhaseViewDto()));
    await thinking;

    // Then
    expect((controller.isThinking, controller.message), (false, null));
  });

  test('stops when the table is closed', () async {
    // Given
    final controller = _controller(
      _Client(),
      thinker: _Thinker(enough: 1 << 50),
    )..hint();

    // When
    final thinking = controller.thinkHarder();
    controller.dispose();

    // Then
    await expectLater(thinking, completes);
  });

  test('playing the card it found is not asked "Are you sure?"', () async {
    // Given
    final client = _Client();
    final controller = _controller(client)
      ..toggleSecondLook()
      ..hint();
    await controller.thinkHarder();

    // When
    await controller.act(_play(_king));

    // Then
    expect(client.submitted, hasLength(1));
  });

  for (final size in const [Size(320, 480), Size(390, 700)]) {
    testWidgets('at ${size.width.toInt()}×${size.height.toInt()}, a tap '
        'beside the hint thinks harder', (tester) async {
      // Given
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = _controller(_Client());
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text('Hint'));
      await tester.pump();

      // When
      await tester.tap(find.text('Think harder'));
      await tester.pump();

      // Then
      expect(find.text('Thinking harder…'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // When
      await tester.pump(const Duration(milliseconds: 100));

      // Then
      expect(find.textContaining('Play the K♣'), findsOneWidget);
      expect(find.text('Think harder'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
