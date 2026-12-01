@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';
import 'package:sheephead_web/src/table_screen.dart';

SeatedPlayer _seat(int id, RelativeSeat seat) => SeatedPlayer(
  id: PlayerId(id),
  seat: seat,
  isPassed: false,
  isDealer: id == 3,
  isPicker: false,
  isGoingAlone: false,
  isToAct: id == 1,
);

PlayerViewDto _view({RevealedCardsDto? revealed}) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [Card(Suit.hearts, Rank.nine), Card(Suit.hearts, Rank.king)],
  opponents: [
    _seat(1, RelativeSeat.left),
    _seat(2, RelativeSeat.across),
    _seat(3, RelativeSeat.right),
  ],
  isMyTurnToAct: false,
  phase: const PickPhaseViewDto(),
  revealed: revealed,
);

class _Client implements IGameClient {
  _Client(this.view);
  @override
  PlayerViewDto view;
  final clock_ = StreamController<TurnClockDto?>.broadcast(sync: true);
  var moreTimeAsks = 0;
  @override
  Stream<TurnClockDto?> get turnClock => clock_.stream;
  @override
  Future<CommandResultDto> askMoreTime() async {
    moreTimeAsks++;
    return const Accepted();
  }

  @override
  Stream<List<String>> get observers => const Stream.empty();
  @override
  Stream<PlayerViewDto> get views => const Stream.empty();
  @override
  Stream<String?> get status => const Stream.empty();
  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();
  @override
  Future<CommandResultDto> submit(CommandDto command) async => const Accepted();
  @override
  Future<CommandResultDto> seatAi(int seat) async => const Accepted();
  @override
  Future<CommandResultDto> setAutopilot({required bool on}) async =>
      const Accepted();
  @override
  void close() {}
}

class _NoAdvice implements IAdvisor {
  @override
  AdviceDto? advise(PlayerViewDto view) => null;
}

Future<void> _show(WidgetTester tester, TableController controller) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: TableScreen(controller: controller)),
  );
}

void main() {
  testWidgets('a player on the clock sees their seconds and can ask for '
      'more time', (tester) async {
    // Given
    final client = _Client(_view());
    await _show(tester, TableController(client, _NoAdvice()));

    // When
    client.clock_.add(
      const TurnClockDto(seat: 0, secondsLeft: 12, canExtend: true),
    );
    await tester.pump();

    // Then
    expect(find.textContaining('12s'), findsOneWidget);
    await tester.tap(find.text('More time'));
    await tester.pump();
    expect(client.moreTimeAsks, 1);
    client.clock_.add(null);
    await tester.pump();
  });

  testWidgets('everyone sees whose decision is being timed', (tester) async {
    // Given
    final client = _Client(_view());
    await _show(tester, TableController(client, _NoAdvice()));

    // When
    client.clock_.add(
      const TurnClockDto(seat: 1, secondsLeft: 9, canExtend: true),
    );
    await tester.pump();

    // Then
    expect(find.textContaining('Player 1: 9s'), findsOneWidget);
    expect(find.text('More time'), findsNothing);
    client.clock_.add(null);
    await tester.pump();
  });

  testWidgets('no countdown at an untimed table', (tester) async {
    // When
    await _show(tester, TableController(_Client(_view()), _NoAdvice()));

    // Then
    expect(find.text('More time'), findsNothing);
    expect(find.textContaining('s left'), findsNothing);
  });
}
