import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/feedback_sender.interface.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';
import 'package:sheephead_web/src/table_screen.dart';

const _scores = [
  PlayerScore(id: PlayerId(0), handPoints: -2, runningTotal: -2),
  PlayerScore(id: PlayerId(1), handPoints: 2, runningTotal: 2),
  PlayerScore(id: PlayerId(2), handPoints: 2, runningTotal: 2),
  PlayerScore(id: PlayerId(3), handPoints: -2, runningTotal: -2),
];

PlayerViewDto _view(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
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
  isMyTurnToAct: false,
  phase: phase,
  standings: _scores,
  handsRemaining: 3,
);

class _Client implements IGameClient {
  _Client(this.view);
  @override
  PlayerViewDto view;
  @override
  Stream<PlayerViewDto> get views => const Stream.empty();
  @override
  Stream<String?> get status => const Stream.empty();
  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();
  @override
  Stream<List<String>> get observers => const Stream.empty();
  @override
  Future<CommandResultDto> submit(CommandDto command) async => const Accepted();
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

class _NoAdvice implements IAdvisor {
  @override
  AdviceDto? advise(PlayerViewDto view) => null;
}

class _Sender implements IFeedbackSender {
  final sent = <Map<String, Object?>>[];
  @override
  Future<String?> send(Map<String, Object?> report) async {
    sent.add(report);
    return 'id';
  }
}

Future<void> _show(
  WidgetTester tester,
  PhaseViewDto phase, {
  IFeedbackSender? sender,
  Size size = const Size(390, 700),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: TableScreen(
        controller: TableController(
          _Client(_view(phase)),
          _NoAdvice(),
          feedback: sender,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 3));
}

void main() {
  testWidgets('when a hand ends, the player can report it on the spot, told '
      'that we will see the hand', (tester) async {
    // Given
    final sender = _Sender();
    await _show(
      tester,
      const HandResultPhaseViewDto(results: _scores),
      sender: sender,
    );

    // When
    await tester.tap(find.text('Report this hand'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('We\'ll see this hand just as you did'),
      findsOneWidget,
    );
    await tester.tap(find.text('Computer played oddly'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    // Then
    expect(sender.sent.single['tags'], ['Computer played oddly']);
    expect((sender.sent.single['state'] as Map)['view'], isNotNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('it is offered after a Leaster and at the end of the game too', (
    tester,
  ) async {
    for (final phase in const [
      LeasterResultPhaseViewDto(results: _scores, blind: []),
      GameResultPhaseViewDto(standings: _scores),
    ]) {
      await _show(tester, phase, sender: _Sender());
      expect(find.text('Report this hand'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('it is not offered mid-hand, or where reports go nowhere', (
    tester,
  ) async {
    await _show(tester, const PickPhaseViewDto(), sender: _Sender());
    expect(find.text('Report this hand'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _show(tester, const HandResultPhaseViewDto(results: _scores));
    expect(find.text('Report this hand'), findsNothing);
  });

  for (final size in const [Size(320, 480), Size(320, 568), Size(430, 800)]) {
    testWidgets('at ${size.width.toInt()}×${size.height.toInt()}, it fits '
        'beside Next hand', (tester) async {
      await _show(
        tester,
        const HandResultPhaseViewDto(results: _scores),
        sender: _Sender(),
        size: size,
      );
      final next = tester.getRect(
        find.widgetWithText(FilledButton, 'Next hand'),
      );
      final report = tester.getRect(
        find.widgetWithText(TextButton, 'Report this hand'),
      );
      expect(tester.takeException(), isNull);
      expect(report.overlaps(next), isFalse);
      for (final r in [next, report]) {
        expect(r.left >= 0 && r.right <= size.width, isTrue);
        expect(r.bottom <= size.height, isTrue);
      }
    });
  }
}
