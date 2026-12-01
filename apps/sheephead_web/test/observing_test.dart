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

const _faceUp = RevealedCardsDto(
  hands: [
    RevealedHandDto(
      playerId: PlayerId(0),
      cards: [Card(Suit.hearts, Rank.nine), Card(Suit.hearts, Rank.king)],
    ),
    RevealedHandDto(
      playerId: PlayerId(1),
      cards: [Card(Suit.clubs, Rank.queen), Card(Suit.diamonds, Rank.seven)],
    ),
    RevealedHandDto(
      playerId: PlayerId(2),
      cards: [Card(Suit.diamonds, Rank.jack), Card(Suit.spades, Rank.ace)],
    ),
    RevealedHandDto(
      playerId: PlayerId(3),
      cards: [Card(Suit.spades, Rank.jack), Card(Suit.hearts, Rank.ace)],
    ),
  ],
  blind: [Card(Suit.diamonds, Rank.nine), Card(Suit.diamonds, Rank.eight)],
  buried: [],
  actingId: PlayerId(1),
);

class _Client implements IGameClient {
  _Client(this.view);
  @override
  PlayerViewDto view;
  final observers_ = StreamController<List<String>>.broadcast(sync: true);
  @override
  Stream<List<String>> get observers => observers_.stream;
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

Future<void> _show(WidgetTester tester, TableController controller) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: TableScreen(controller: controller)),
  );
}

void main() {
  testWidgets('players are told who is observing', (tester) async {
    // Given
    final client = _Client(_view());
    final controller = TableController(client, _NoAdvice(), tableCode: 'ABCD');
    await _show(tester, controller);

    // When
    client.observers_.add(['Janice']);
    await tester.pump();

    // Then
    expect(find.textContaining('Janice is observing'), findsOneWidget);
  });

  testWidgets('nothing is said while nobody is observing', (tester) async {
    // When
    await _show(tester, TableController(_Client(_view()), _NoAdvice()));

    // Then
    expect(find.textContaining('observing'), findsNothing);
  });

  testWidgets('an observer sees every hand and the blind face up, and has '
      'no cards to play', (tester) async {
    // When
    await _show(
      tester,
      TableController(
        _Client(_view(revealed: _faceUp)),
        _NoAdvice(),
        tableCode: 'ABCD',
        isObserving: true,
      ),
    );

    // Then
    expect(tester.takeException(), isNull);
    for (var seat = 0; seat < 4; seat++) {
      expect(find.byKey(Key('revealed-hand-$seat')), findsOneWidget);
    }
    expect(find.byKey(const Key('revealed-blind')), findsOneWidget);
    expect(find.textContaining('Watching'), findsOneWidget);
    final tappable = tester
        .widgetList<CardWidget>(find.byType(CardWidget))
        .where((c) => c.onTap != null);
    expect(tappable, isEmpty);
  });

  testWidgets('a player at a face-up table sees the others\' hands and the '
      'blind, and still holds their own', (tester) async {
    // Given
    final view = PlayerViewDto(
      id: const PlayerId(0),
      hand: const [Card(Suit.hearts, Rank.nine), Card(Suit.hearts, Rank.king)],
      opponents: [
        _seat(1, RelativeSeat.left),
        _seat(2, RelativeSeat.across),
        _seat(3, RelativeSeat.right),
      ],
      isMyTurnToAct: true,
      phase: const PickPhaseViewDto(),
      revealed: _faceUp,
    );

    // When
    await _show(tester, TableController(_Client(view), _NoAdvice()));

    // Then
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('revealed-hand-0')), findsNothing);
    for (var seat = 1; seat < 4; seat++) {
      expect(find.byKey(Key('revealed-hand-$seat')), findsOneWidget);
    }
    expect(find.byKey(const Key('revealed-blind')), findsOneWidget);
    expect(find.text('Pick'), findsOneWidget);
    expect(find.textContaining('Watching'), findsNothing);
  });

  testWidgets('a player is told who deals and sits out', (tester) async {
    // Given
    final view = PlayerViewDto(
      id: const PlayerId(0),
      hand: const [Card(Suit.hearts, Rank.nine)],
      opponents: [
        _seat(1, RelativeSeat.left),
        _seat(2, RelativeSeat.across),
        _seat(3, RelativeSeat.right),
      ],
      isMyTurnToAct: false,
      phase: const PickPhaseViewDto(),
      sittingOutId: const PlayerId(4),
    );

    // When
    await _show(tester, TableController(_Client(view), _NoAdvice()));

    // Then
    expect(find.textContaining('Player 4 deals and sits out'), findsOneWidget);
  });

  testWidgets('the sitting dealer watches every hand face up and has nothing '
      'to play', (tester) async {
    // Given
    final view = PlayerViewDto(
      id: const PlayerId(0),
      hand: const [Card(Suit.hearts, Rank.nine), Card(Suit.hearts, Rank.king)],
      opponents: [
        _seat(1, RelativeSeat.left),
        _seat(2, RelativeSeat.across),
        _seat(3, RelativeSeat.right),
      ],
      isMyTurnToAct: false,
      phase: const PickPhaseViewDto(),
      revealed: _faceUp,
      sittingOutId: const PlayerId(4),
      isISittingOut: true,
    );

    // When
    await _show(tester, TableController(_Client(view), _NoAdvice()));

    // Then
    expect(tester.takeException(), isNull);
    expect(
      find.textContaining('You deal this hand and sit out'),
      findsOneWidget,
    );
    for (var seat = 0; seat < 4; seat++) {
      expect(find.byKey(Key('revealed-hand-$seat')), findsOneWidget);
    }
    final tappable = tester
        .widgetList<CardWidget>(find.byType(CardWidget))
        .where((c) => c.onTap != null);
    expect(tappable, isEmpty);
    expect(find.byTooltip('Play for me'), findsNothing);
  });

  testWidgets('a hand result lists all five at the table, the sitting dealer '
      'too', (tester) async {
    // Given
    final view = PlayerViewDto(
      id: const PlayerId(0),
      hand: const [],
      opponents: [
        _seat(1, RelativeSeat.left),
        _seat(2, RelativeSeat.across),
        _seat(3, RelativeSeat.right),
      ],
      isMyTurnToAct: false,
      phase: const HandResultPhaseViewDto(
        results: [
          PlayerScore(id: PlayerId(0), handPoints: 2, runningTotal: 2),
          PlayerScore(id: PlayerId(1), handPoints: -2, runningTotal: -2),
          PlayerScore(id: PlayerId(2), handPoints: 2, runningTotal: 2),
          PlayerScore(id: PlayerId(3), handPoints: -2, runningTotal: -2),
          PlayerScore(id: PlayerId(4), handPoints: 0, runningTotal: 0),
        ],
      ),
      sittingOutId: const PlayerId(4),
    );

    // When
    await _show(tester, TableController(_Client(view), _NoAdvice()));

    // Then
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Player 4'), findsWidgets);
  });
}
