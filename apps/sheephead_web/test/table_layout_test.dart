@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/table_controller.dart';
import 'package:sheephead_web/src/table_screen.dart';

const _left = PlayerId(1);
const _across = PlayerId(2);
const _right = PlayerId(3);

SeatedPlayer _seat(PlayerId id, RelativeSeat seat, Card card) => SeatedPlayer(
  id: id,
  seat: seat,
  isPassed: false,
  isDealer: id == _right,
  isPicker: false,
  isGoingAlone: false,
  isDeclinedSteal: true,
  cardPlayed: card,
);

/// A crowded moment: every seat has played, doubles, scores, partner odds.
PlayerViewDto _busyIn(PhaseViewDto phase) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [
    Card(Suit.clubs, Rank.jack),
    Card(Suit.spades, Rank.jack),
    Card(Suit.diamonds, Rank.eight),
    Card(Suit.spades, Rank.king),
    Card(Suit.spades, Rank.nine),
  ],
  opponents: [
    _seat(_left, RelativeSeat.left, const Card(Suit.hearts, Rank.queen)),
    _seat(_across, RelativeSeat.across, const Card(Suit.spades, Rank.ace)),
    _seat(_right, RelativeSeat.right, const Card(Suit.diamonds, Rank.jack)),
  ],
  isMyTurnToAct: true,
  isIPicker: true,
  isDoublesHand: true,
  queuedDoublesHands: 2,
  phase: phase,
  partnerEstimates: const [
    PartnerEstimateDto(playerId: _left, percent: 12, evidence: []),
    PartnerEstimateDto(playerId: _across, percent: 61, evidence: []),
    PartnerEstimateDto(playerId: _right, percent: 27, evidence: []),
  ],
  standings: const [
    PlayerScore(id: PlayerId(0), handPoints: 0, runningTotal: 16),
    PlayerScore(id: _left, handPoints: 0, runningTotal: -8),
    PlayerScore(id: _across, handPoints: 0, runningTotal: 2),
    PlayerScore(id: _right, handPoints: 0, runningTotal: -10),
  ],
  handsRemaining: 1,
);

final _busy = _busyIn(
  const TrickPlayPhaseViewDto(
    legalCards: [Card(Suit.spades, Rank.king), Card(Suit.spades, Rank.nine)],
  ),
);

final _handResult = _busyIn(
  const HandResultPhaseViewDto(
    pickingSideCardPoints: 67,
    results: [
      PlayerScore(id: PlayerId(0), handPoints: -3, runningTotal: -3),
      PlayerScore(id: _left, handPoints: -3, runningTotal: -3),
      PlayerScore(id: _across, handPoints: -3, runningTotal: -3),
      PlayerScore(id: _right, handPoints: 9, runningTotal: 9),
    ],
  ),
);

class _Client implements IGameClient {
  _Client([PlayerViewDto? shown]) : view = shown ?? _busy;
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

class _LongWinded implements IAdvisor {
  @override
  AdviceDto advise(PlayerViewDto view) => const AdviceDto(
    command: PassCommandDto(PlayerId(0)),
    summary: 'Play the 9♠',
    reasons: [
      'A friend\'s J♦ is winning, but an enemy still plays after you and '
          'might beat it.',
      'Don\'t risk points on it, and don\'t waste a winner on your own '
          'friend: play your cheapest card, the 9♠.',
    ],
  );
}

void main() {
  for (final size in const [
    Size(390, 844),
    Size(1280, 600),
    Size(1920, 1000),
  ]) {
    testWidgets('a crowded table fits a ${size.width}x${size.height} screen '
        'with every seat full size', (tester) async {
      // Given
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = TableController(_Client(), _LongWinded())
        ..toggleCardGuide()
        ..toggleAutoHint();

      // When
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );

      // Then
      expect(tester.takeException(), isNull);
      for (final label in ['Q♥', 'A♠', 'J♦']) {
        final played = find.byWidgetPredicate(
          (w) => w is CardWidget && w.card.label == label,
        );
        expect(tester.getSize(played).width, greaterThanOrEqualTo(44));
      }
    });
  }

  for (final size in const [
    Size(390, 844),
    Size(1280, 600),
    Size(1920, 1000),
  ]) {
    testWidgets('a hand result fits a ${size.width}x${size.height} screen', (
      tester,
    ) async {
      // Given
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = TableController(_Client(_handResult), _LongWinded())
        ..toggleCardGuide();

      // When
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );

      // Then
      expect(tester.takeException(), isNull);
      expect(find.text('Hand result'), findsOneWidget);
    });
  }

  for (final (tricks, points, said) in [
    (TricksTaken.all, 120, 'The picking side took all the tricks.'),
    (TricksTaken.none, 0, 'The picking side took no tricks.'),
    (TricksTaken.some, 120, 'The picking side took 120 card points.'),
  ]) {
    testWidgets('a hand where the picking side took ${tricks.name} of the '
        'tricks is told as "$said"', (tester) async {
      // Given
      final result = _busyIn(
        HandResultPhaseViewDto(
          pickingSideCardPoints: points,
          pickingSideTricks: tricks,
          results: const [],
        ),
      );
      final controller = TableController(_Client(result), _LongWinded());

      // When
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );

      // Then
      expect(find.text(said), findsOneWidget);
    });
  }

  testWidgets('a lay down is announced at the trick result, and fits a '
      'phone', (tester) async {
    // Given
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final laidDown = _busyIn(
      const TrickResultPhaseViewDto(
        cardPlayed: Card(Suit.clubs, Rank.jack),
        trickWinnerId: _across,
        layingDownId: _across,
      ),
    );
    final controller = TableController(_Client(laidDown), _LongWinded());

    // When
    await tester.pumpWidget(
      MaterialApp(home: TableScreen(controller: controller)),
    );

    // Then
    expect(tester.takeException(), isNull);
    expect(
      find.textContaining('will win all remaining tricks'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a human ranked table\'s invite link is the match\'s own', (
    tester,
  ) async {
    // Given
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final controller = TableController(
      _Client(),
      _LongWinded(),
      tableCode: 'ABCD',
      inviteParameter: 'h',
    );
    await tester.pumpWidget(
      MaterialApp(home: TableScreen(controller: controller)),
    );

    // When
    await tester.tap(find.byTooltip('Copy invite link'));
    await tester.pump();

    // Then
    expect(Uri.parse(copied!).queryParameters, {'h': 'ABCD'});
    await tester.pump(const Duration(seconds: 5));
  });
}
