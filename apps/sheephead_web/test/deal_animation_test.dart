@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/feedback_sender.interface.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/seat_tokens.dart';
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

class _Sender implements IFeedbackSender {
  final sent = <Map<String, Object?>>[];
  @override
  Future<String?> send(Map<String, Object?> report) async {
    sent.add(report);
    return 'r1';
  }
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

final _dealtCards = find.byWidgetPredicate(
  (w) => '${w.key}'.contains('dealt-card'),
);

void main() {
  PlayerViewDto newDeal() => PlayerViewDto(
    id: const PlayerId(0),
    hand: const [Card(Suit.hearts, Rank.nine), Card(Suit.clubs, Rank.jack)],
    opponents: [
      _seat(1, RelativeSeat.left),
      _seat(2, RelativeSeat.across),
      _seat(3, RelativeSeat.right),
    ],
    isMyTurnToAct: false,
    phase: const PickPhaseViewDto(),
  );

  testWidgets('a new deal is shown being dealt, and says who deals and who '
      'picks first', (tester) async {
    // When
    await _show(tester, TableController(_Client(newDeal()), _NoAdvice()));

    // Then: seat 3 deals (see _seat), seat 1 is to act.
    expect(find.text('Player 3 deals. Player 1 picks first.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_dealtCards, findsWidgets);

    // When
    await tester.pump(const Duration(seconds: 2));

    // Then
    expect(find.textContaining('deals.'), findsNothing);
    expect(_dealtCards, findsNothing);
  });

  testWidgets('a tap skips the deal', (tester) async {
    // Given
    await _show(tester, TableController(_Client(newDeal()), _NoAdvice()));

    // When
    await tester.tap(find.byKey(const Key('deal-overlay')));
    await tester.pump();

    // Then
    expect(find.textContaining('deals.'), findsNothing);
  });

  testWidgets('with reduced motion, the caption shows but no cards fly', (
    tester,
  ) async {
    // When
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          disableAnimations: true,
        ),
        child: MaterialApp(
          home: TableScreen(
            controller: TableController(_Client(newDeal()), _NoAdvice()),
          ),
        ),
      ),
    );

    // Then
    expect(find.textContaining('deals.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_dealtCards, findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the player the game waits on glows, and only them', (
    tester,
  ) async {
    // When
    await _show(tester, TableController(_Client(newDeal()), _NoAdvice()));
    await tester.pump(const Duration(seconds: 2));

    // Then
    expect(find.byKey(const Key('to-act')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('to-act')),
        matching: find.textContaining('Player 1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the player sets card time and trick time apart, from the '
      'table', (tester) async {
    // Given
    final controller = TableController(_Client(newDeal()), _NoAdvice());
    await _show(tester, controller);
    await tester.pump(const Duration(seconds: 2));

    // When
    await tester.tap(find.byKey(const Key('speed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('card-3 s')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('trick-8 s')));
    await tester.pump();

    // Then
    expect(controller.cardSeconds, 3);
    expect(controller.trickSeconds, 8);

    // And the quickest pace is there too.
    await tester.tap(find.byKey(const Key('card-¼ s')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('trick-½ s')));
    await tester.pump();
    expect(controller.cardSeconds, 0.25);
    expect(controller.trickSeconds, 0.5);

    // And how long a big moment is shown.
    await tester.tap(find.byKey(const Key('event-1 s')));
    await tester.pump();
    expect(controller.eventSeconds, 1);
  });

  testWidgets('the dealer\'s seat shows the dealer button, and the key says '
      'what every token means', (tester) async {
    // Given
    await _show(tester, TableController(_Client(newDeal()), _NoAdvice()));
    await tester.pump(const Duration(seconds: 2));

    // Then
    expect(
      find.byWidgetPredicate(
        (w) => w is TokenIcon && w.token == SeatToken.dealer,
      ),
      findsOneWidget,
    );

    // When
    await tester.tap(find.byTooltip('Help settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('table-key')));
    await tester.pumpAndSettle();

    // Then
    for (final token in SeatToken.values) {
      expect(find.text(token.meaning), findsOneWidget);
    }
  });

  testWidgets('a player sends feedback from the table in a few taps, told '
      'what goes with it', (tester) async {
    // Given
    final sender = _Sender();
    await _show(
      tester,
      TableController(_Client(newDeal()), _NoAdvice(), feedback: sender),
    );
    await tester.pump(const Duration(seconds: 2));

    // When
    await tester.tap(find.byTooltip('Help settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report a problem or idea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Computer played oddly'));
    await tester.enterText(find.byType(TextField), 'Why the J♦?');
    expect(
      find.textContaining('We\'ll see this hand just as you did'),
      findsOneWidget,
    );
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    // Then
    expect(sender.sent.single['tags'], ['Computer played oddly']);
    expect(sender.sent.single['comment'], 'Why the J♦?');
    expect(find.textContaining('Thanks'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
