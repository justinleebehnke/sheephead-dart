@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/card_widget.dart';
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
  PlayerViewDto picker({List<Card> bury = const []}) => PlayerViewDto(
    id: const PlayerId(0),
    hand: const [Card(Suit.hearts, Rank.nine), Card(Suit.clubs, Rank.jack)],
    opponents: [
      _seat(1, RelativeSeat.left),
      _seat(2, RelativeSeat.across),
      _seat(3, RelativeSeat.right),
    ],
    isMyTurnToAct: false,
    isIPicker: true,
    isCountingAidAllowed: true,
    myBury: bury,
    phase: const TrickPlayPhaseViewDto(),
  );

  const bury = [Card(Suit.clubs, Rank.ace), Card(Suit.spades, Rank.ten)];

  testWidgets('a picker can look at what they buried', (tester) async {
    // Given
    final controller = TableController(
      _Client(picker(bury: bury)),
      _NoAdvice(),
    );
    addTearDown(controller.dispose);
    await _show(tester, controller);

    // When
    await tester.tap(find.byKey(const Key('my-bury')));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('You buried'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(CardWidget),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('with nothing buried by this player, there is no bury to look '
      'at', (tester) async {
    // When
    final controller = TableController(_Client(picker()), _NoAdvice());
    addTearDown(controller.dispose);
    await _show(tester, controller);

    // Then
    expect(find.byKey(const Key('my-bury')), findsNothing);
  });

  testWidgets('the trick history shows what the picker buried', (tester) async {
    // Given
    final controller = TableController(
      _Client(picker(bury: bury)),
      _NoAdvice(),
    );
    addTearDown(controller.dispose);
    await _show(tester, controller);

    // When
    await tester.tap(find.byTooltip('Tricks taken this hand'));
    await tester.pumpAndSettle();

    // Then
    expect(find.text('You buried'), findsOneWidget);
  });

  for (final isOn in [true, false]) {
    testWidgets('the pop-ups show the trump star only with the card guide '
        'on: ${isOn ? 'on' : 'off'}', (tester) async {
      // Given
      final controller = TableController(
        _Client(picker(bury: const [Card(Suit.clubs, Rank.queen)])),
        _NoAdvice(),
      );
      addTearDown(controller.dispose);
      if (isOn) controller.toggleCardGuide();
      await _show(tester, controller);
      Finder starsIn(Type popUp) =>
          find.descendant(of: find.byType(popUp), matching: find.text('★'));

      // When
      await tester.tap(find.byKey(const Key('my-bury')));
      await tester.pumpAndSettle();
      final inBury = starsIn(AlertDialog).evaluate().isNotEmpty;
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tricks taken this hand'));
      await tester.pumpAndSettle();
      final inHistory = starsIn(BottomSheet).evaluate().isNotEmpty;

      // Then
      expect((inBury, inHistory), (isOn, isOn));
    });
  }
}
