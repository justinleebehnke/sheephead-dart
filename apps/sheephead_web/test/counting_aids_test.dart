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
  PlayerViewDto counting({required bool allowed}) => PlayerViewDto(
    id: const PlayerId(0),
    hand: const [Card(Suit.hearts, Rank.nine), Card(Suit.clubs, Rank.jack)],
    opponents: [
      _seat(1, RelativeSeat.left),
      _seat(2, RelativeSeat.across),
      _seat(3, RelativeSeat.right),
    ],
    isMyTurnToAct: false,
    isCountingAidAllowed: allowed,
    phase: const TrickPlayPhaseViewDto(
      history: [
        TakenTrickDto(
          plays: [
            PlayedCardDto(
              playerId: PlayerId(1),
              card: Card(Suit.clubs, Rank.queen),
            ),
            PlayedCardDto(
              playerId: PlayerId(2),
              card: Card(Suit.diamonds, Rank.eight),
            ),
            PlayedCardDto(
              playerId: PlayerId(3),
              card: Card(Suit.hearts, Rank.ace),
            ),
            PlayedCardDto(
              playerId: PlayerId(0),
              card: Card(Suit.spades, Rank.nine),
            ),
          ],
          winnerId: PlayerId(1),
          points: 14,
        ),
      ],
    ),
  );

  testWidgets('counting aids the player switched on are shown', (tester) async {
    // Given
    final controller =
        TableController(_Client(counting(allowed: true)), _NoAdvice())
          ..toggleCardTracker()
          ..toggleTrumpCount()
          ..toggleHandPoints();

    // When
    await _show(tester, controller);

    // Then
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Trump played: 2 of 14'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('trick-pile')),
        matching: find.text('14'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('tracker-trump')), findsOneWidget);
    expect(find.byKey(const Key('tracker-hearts')), findsOneWidget);
  });

  testWidgets('a table that forbids counting aids offers none', (tester) async {
    // Given
    final controller = TableController(
      _Client(counting(allowed: false)),
      _NoAdvice(),
    )..toggleTrumpCount();

    // When
    await _show(tester, controller);
    await tester.tap(find.byTooltip('Help settings'));
    await tester.pumpAndSettle();

    // Then
    expect(find.textContaining('Trump played'), findsNothing);
    expect(find.text('Card tracker'), findsNothing);
    expect(find.byKey(const Key('trick-pile')), findsOneWidget);
    expect(find.byKey(const Key('pile-points')), findsNothing);
  });

  testWidgets('a table that forbids counting aids has no trick history: '
      'players remember the cards, as at a real table', (tester) async {
    // When
    await _show(
      tester,
      TableController(_Client(counting(allowed: false)), _NoAdvice()),
    );

    // Then
    expect(find.byTooltip('Tricks taken this hand'), findsNothing);
  });

  testWidgets('a table with helps off has no trick history', (tester) async {
    // When
    await _show(
      tester,
      TableController(
        _Client(counting(allowed: true)),
        _NoAdvice(),
        areHelpsAllowed: false,
      ),
    );

    // Then
    expect(find.byTooltip('Tricks taken this hand'), findsNothing);
  });

  testWidgets('elsewhere the trick history is there', (tester) async {
    // When
    await _show(
      tester,
      TableController(_Client(counting(allowed: true)), _NoAdvice()),
    );

    // Then
    expect(find.byTooltip('Tricks taken this hand'), findsOneWidget);
  });
}
