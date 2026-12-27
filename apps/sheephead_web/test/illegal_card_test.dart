@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/settings_store.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';
import 'package:sheephead_web/src/table_screen.dart';

const _qh = Card(Suit.hearts, Rank.queen);
const _kh = Card(Suit.hearts, Rank.king);
const _nineH = Card(Suit.hearts, Rank.nine);
const _nineS = Card(Suit.spades, Rank.nine);
const _heartNote = 'Hearts were led, and you have a heart.';
const _queenNote = 'Q♥ is trump. You still have a heart.';

/// The A♥ was led and this player, holding two hearts, is to play.
final _myTurn = PlayerViewDto(
  id: const PlayerId(0),
  hand: const [_qh, _kh, _nineH, _nineS],
  opponents: [
    for (var id = 1; id < 4; id++)
      SeatedPlayer(
        id: PlayerId(id),
        seat: RelativeSeat.values[id - 1],
        isPassed: false,
        isDealer: id == 3,
        isPicker: id == 2,
        isGoingAlone: false,
        cardPlayed: id == 3 ? const Card(Suit.hearts, Rank.ace) : null,
      ),
  ],
  isMyTurnToAct: true,
  phase: const TrickPlayPhaseViewDto(
    leadSuit: Suit.hearts,
    trick: [
      PlayedCardDto(playerId: PlayerId(3), card: Card(Suit.hearts, Rank.ace)),
    ],
    legalCards: [_kh, _nineH],
  ),
);

class _FakeClient implements IGameClient {
  final _views = StreamController<PlayerViewDto>.broadcast(sync: true);
  final submitted = <CommandDto>[];
  @override
  PlayerViewDto view = _myTurn;
  void push(PlayerViewDto next) => _views.add(view = next);
  @override
  Stream<PlayerViewDto> get views => _views.stream;
  @override
  Stream<String?> get status => const Stream.empty();
  @override
  Stream<List<TableSeatDto>> get seats => const Stream.empty();
  @override
  Stream<List<String>> get observers => const Stream.empty();
  @override
  Stream<TurnClockDto?> get turnClock => const Stream.empty();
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
  Future<CommandResultDto> askMoreTime() async => const Accepted();
  @override
  void close() {}
}

class _NoAdvice implements IAdvisor {
  @override
  AdviceDto? advise(PlayerViewDto view) => null;
}

class _FakeStore implements ISettingsStore {
  String? saved;
  @override
  String? load() => saved;
  @override
  void save(String json) => saved = json;
}

void main() {
  late _FakeClient client;
  late _FakeStore store;
  late TableController controller;

  setUp(() {
    client = _FakeClient();
    store = _FakeStore();
    controller = TableController(
      client,
      _NoAdvice(),
      timeScale: 0.001,
      pace: store,
    );
  });

  group('the controller', () {
    test('plays a legal card', () async {
      // When
      await controller.play(_kh);

      // Then
      expect((client.submitted.single as PlayCardCommandDto).card, _kh);
      expect(controller.refusedCard, isNull);
    });

    test('keeps an illegal card and says why, sending nothing', () async {
      // When
      await controller.play(_qh);

      // Then
      expect(client.submitted, isEmpty);
      expect(controller.refusedCard, _qh);
      expect(controller.message, _queenNote);
    });

    test('shows the legal cards only from the second wrong try', () async {
      // When
      await controller.play(_nineS);
      final afterOne = controller.showsLegalCards;
      await controller.play(_nineS);

      // Then
      expect(afterOne, isFalse);
      expect(controller.showsLegalCards, isTrue);
      expect(controller.refusals, 2);
    });

    test('a legal card after a wrong try clears the note', () async {
      // Given
      await controller.play(_nineS);

      // When
      await controller.play(_kh);

      // Then
      expect(controller.message, isNull);
    });

    test('the game moving on forgets the wrong tries', () async {
      // Given
      await controller.play(_nineS);
      await controller.play(_nineS);

      // When
      client.push(_myTurn);

      // Then
      expect(controller.message, isNull);
      expect(controller.refusedCard, isNull);
      expect(controller.showsLegalCards, isFalse);
    });

    test('dimming is off by default, and kept once switched on', () {
      // When
      final before = controller.isIllegalDimmed;
      controller.toggleIllegalDimmed();

      // Then
      expect(before, isFalse);
      expect((jsonDecode(store.saved!) as Map)['dimIllegal'], isTrue);
      expect(
        TableController(client, _NoAdvice(), pace: store).isIllegalDimmed,
        isTrue,
      );
    });
  });

  group('the table', () {
    Finder inHand(Card card) =>
        find.byWidgetPredicate((w) => w is CardWidget && w.card == card);
    CardWidget shown(WidgetTester tester, Card card) =>
        tester.widget<CardWidget>(inHand(card));

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('every card looks playable', (tester) async {
      // When
      await open(tester);

      // Then
      expect([
        for (final c in _myTurn.hand)
          (shown(tester, c).enabled, shown(tester, c).isLifted),
      ], everyElement((true, false)));
    });

    testWidgets('an illegal card shakes, settles where it was, and a note '
        'says why', (tester) async {
      // Given
      await open(tester);
      final home = tester.getTopLeft(inHand(_nineS));

      // When
      await tester.tap(inHand(_nineS));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final during = tester.getTopLeft(inHand(_nineS));
      final neighbour = tester.getTopLeft(inHand(_nineH));
      await tester.pumpAndSettle();

      // Then
      expect(during.dx, isNot(closeTo(home.dx, 0.5)));
      expect(tester.getTopLeft(inHand(_nineH)), neighbour);
      expect(tester.getTopLeft(inHand(_nineS)), home);
      expect(find.text(_heartNote), findsOneWidget);
      expect(client.submitted, isEmpty);
    });

    testWidgets('a second wrong try lifts the cards that can be played', (
      tester,
    ) async {
      // Given
      await open(tester);

      // When
      await tester.tap(inHand(_nineS));
      await tester.pumpAndSettle();
      await tester.tap(inHand(_qh));
      await tester.pumpAndSettle();

      // Then
      expect(
        [for (final c in _myTurn.hand) shown(tester, c).isLifted],
        [false, true, true, false],
      );
      expect(find.text(_queenNote), findsOneWidget);
    });

    testWidgets('with dimming switched on in the menu, illegal cards are '
        'dimmed and do nothing', (tester) async {
      // Given
      await open(tester);

      // When
      await tester.tap(find.byTooltip('Help settings'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          CheckedPopupMenuItem<VoidCallback>,
          'Dim cards I can\'t play',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(inHand(_nineS));
      await tester.pumpAndSettle();

      // Then
      expect(
        [for (final c in _myTurn.hand) shown(tester, c).enabled],
        [false, true, true, false],
      );
      expect(controller.message, isNull);
      expect(client.submitted, isEmpty);
    });
  });
}
