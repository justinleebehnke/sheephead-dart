@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/event_overlay.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/seat_tokens.dart';
import 'package:sheephead_web/src/table_controller.dart';

PlayerViewDto _table({
  required bool picked,
  bool alone = false,
  bool stole = false,
  bool buried = false,
}) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: [
    SeatedPlayer(
      id: const PlayerId(1),
      seat: RelativeSeat.left,
      isPassed: false,
      isDealer: false,
      isPicker: picked,
      isGoingAlone: alone,
      isStealer: stole,
      isPartnerCardBuried: buried,
    ),
  ],
  isMyTurnToAct: true,
  phase: const TrickPlayPhaseViewDto(),
);

class _Client implements IGameClient {
  final views_ = StreamController<PlayerViewDto>.broadcast(sync: true);
  @override
  PlayerViewDto view = _table(picked: false);
  @override
  Stream<PlayerViewDto> get views => views_.stream;
  @override
  Stream<String?> get status => const Stream.empty();
  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();
  @override
  Stream<List<String>> get observers => const Stream.empty();
  @override
  Stream<TurnClockDto?> get turnClock => const Stream.empty();
  @override
  Future<CommandResultDto> submit(CommandDto command) async => const Accepted();
  @override
  Future<CommandResultDto> seatAi(int seat) async => const Accepted();
  @override
  Future<CommandResultDto> setAutopilot({required bool on}) async =>
      const Accepted();
  @override
  Future<CommandResultDto> askMoreTime() async => const Accepted();
  @override
  void close() {}
}

class _NoAdvice implements IAdvisor {
  @override
  AdviceDto? advise(PlayerViewDto view) => null;
}

void main() {
  testWidgets('a pick is shown: the picker token grows big in the middle, '
      'then goes to its player', (tester) async {
    // Given
    final client = _Client();
    final controller = TableController(client, _NoAdvice());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (_, _) => EventOverlay(controller: controller),
          ),
        ),
      ),
    );

    // When
    client.views_.add(client.view = _table(picked: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Then
    final token = find.byWidgetPredicate(
      (w) => w is TokenIcon && w.token == SeatToken.picker,
    );
    expect(token, findsOneWidget);
    expect(tester.getSize(token).width, greaterThan(70));
    // The table goes dark behind it, while it holds.
    final dim = tester.widget<ColoredBox>(find.byKey(const Key('event-dim')));
    expect(dim.color.a, greaterThan(0.5));
    await tester.pump(const Duration(seconds: 1));
    expect(token, findsOneWidget, reason: 'still holding, a while longer');
    await tester.pump(const Duration(seconds: 2));
    expect(token, findsNothing);
  });

  testWidgets('a chop is acted out, an axe splitting the J♦, then the split '
      'J♦ goes to the picker', (tester) async {
    // Given
    final client = _Client()..view = _table(picked: true);
    final controller = TableController(client, _NoAdvice());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (_, _) => EventOverlay(controller: controller),
          ),
        ),
      ),
    );

    // When
    client.views_.add(client.view = _table(picked: true, alone: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Then
    expect(find.byKey(const Key('chop-scene')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1800));
    expect(find.byKey(const Key('chop-scene')), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is TokenIcon && w.token == SeatToken.chopped,
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));
  });

  for (final (name, change, key, token) in [
    (
      'a steal is acted out, a crook dragging the blind away, then its '
          'token goes to the stealer',
      _table(picked: false, stole: true, alone: true),
      'steal-scene',
      SeatToken.stole,
    ),
    (
      'a buried J♦ is acted out, the card sinking into the ground, then its '
          'token goes to the picker',
      _table(picked: true, alone: true, buried: true),
      'bury-scene',
      SeatToken.buriedJack,
    ),
  ]) {
    testWidgets(name, (tester) async {
      // Given
      final client = _Client()..view = _table(picked: true);
      final controller = TableController(client, _NoAdvice());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: controller,
              builder: (_, _) => EventOverlay(controller: controller),
            ),
          ),
        ),
      );

      // When
      client.views_.add(client.view = change);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Then
      expect(find.byKey(Key(key)), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1800));
      expect(find.byKey(Key(key)), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is TokenIcon && w.token == token),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('a big trick\'s coin is see-through and the table barely '
      'darkens, so the trick\'s cards can still be read', (tester) async {
    // Given
    final client = _Client();
    final controller = TableController(client, _NoAdvice());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (_, _) => EventOverlay(controller: controller),
          ),
        ),
      ),
    );

    // When
    client.views_.add(
      client.view = PlayerViewDto(
        id: const PlayerId(0),
        hand: const [],
        opponents: const [
          SeatedPlayer(
            id: PlayerId(1),
            seat: RelativeSeat.left,
            isPassed: false,
            isDealer: false,
            isPicker: false,
            isGoingAlone: false,
            cardPlayed: Card(Suit.hearts, Rank.ace),
          ),
          SeatedPlayer(
            id: PlayerId(2),
            seat: RelativeSeat.across,
            isPassed: false,
            isDealer: false,
            isPicker: false,
            isGoingAlone: false,
            cardPlayed: Card(Suit.hearts, Rank.ten),
          ),
        ],
        isMyTurnToAct: false,
        phase: const TrickResultPhaseViewDto(
          cardPlayed: Card(Suit.clubs, Rank.ace),
          trickWinnerId: PlayerId(1),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Then
    final coin = tester.widget<Opacity>(
      find.byKey(const Key('table-event-opacity')),
    );
    expect(coin.opacity, lessThanOrEqualTo(0.5));
    final dim = tester.widget<ColoredBox>(find.byKey(const Key('event-dim')));
    expect(dim.color.a, lessThan(0.2));
  });
}
