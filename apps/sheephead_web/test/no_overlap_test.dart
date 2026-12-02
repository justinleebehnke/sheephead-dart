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

SeatedPlayer _seat(int id, RelativeSeat seat, Card card) => SeatedPlayer(
  id: PlayerId(id),
  seat: seat,
  isPassed: false,
  isDealer: id == 3,
  isPicker: id == 2,
  isGoingAlone: false,
  isToAct: id == 3,
  cardPlayed: card,
);

/// The busiest table the game can show: four cards in the trick, a full
/// hand, partner odds, and the game waiting on someone.
final _crowded = PlayerViewDto(
  id: const PlayerId(0),
  hand: const [
    Card(Suit.clubs, Rank.jack),
    Card(Suit.hearts, Rank.jack),
    Card(Suit.clubs, Rank.ten),
    Card(Suit.clubs, Rank.king),
    Card(Suit.spades, Rank.nine),
    Card(Suit.hearts, Rank.ten),
  ],
  opponents: [
    _seat(1, RelativeSeat.left, const Card(Suit.hearts, Rank.king)),
    _seat(2, RelativeSeat.across, const Card(Suit.diamonds, Rank.nine)),
    _seat(3, RelativeSeat.right, const Card(Suit.hearts, Rank.ace)),
  ],
  isMyTurnToAct: false,
  phase: const TrickPlayPhaseViewDto(
    trick: [
      PlayedCardDto(playerId: PlayerId(0), card: Card(Suit.hearts, Rank.nine)),
    ],
  ),
  partnerEstimates: const [
    PartnerEstimateDto(playerId: PlayerId(1), percent: 39, evidence: []),
    PartnerEstimateDto(playerId: PlayerId(3), percent: 39, evidence: []),
  ],
  standings: const [
    PlayerScore(id: PlayerId(0), handPoints: 0, runningTotal: -12),
    PlayerScore(id: PlayerId(1), handPoints: 0, runningTotal: 0),
    PlayerScore(id: PlayerId(2), handPoints: 0, runningTotal: 24),
    PlayerScore(id: PlayerId(3), handPoints: 0, runningTotal: -12),
  ],
  handsRemaining: 16,
);

class _Client implements IGameClient {
  final seats_ = StreamController<List<TableSeatDto>>.broadcast(sync: true);
  @override
  PlayerViewDto view = _crowded;
  @override
  Stream<PlayerViewDto> get views => const Stream.empty();
  @override
  Stream<String?> get status => const Stream.empty();
  @override
  Stream<List<TableSeatDto>> get seats => seats_.stream;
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

Rect _rect(WidgetTester tester, Finder f) => tester.getRect(f);

bool _overlaps(Rect a, Rect b) {
  final i = a.intersect(b);
  return i.width > 0.5 && i.height > 0.5;
}

void main() {
  // Phone screens as a browser leaves them: its own bars take some height.
  for (final size in const [
    Size(320, 480),
    Size(375, 560),
    Size(390, 700),
    Size(430, 800),
  ]) {
    testWidgets('at ${size.width.toInt()}×${size.height.toInt()}, nothing on '
        'a crowded table overlaps or leaves the screen', (tester) async {
      // Given
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = _Client();
      final controller = TableController(client, _NoAdvice());
      await controller.setAutopilot(on: true);

      // When
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );
      client.seats_.add(const [
        TableSeatDto(
          seat: 0,
          kind: TableSeatKind.human,
          name: 'Atreus',
          isConnected: true,
        ),
        TableSeatDto(
          seat: 1,
          kind: TableSeatKind.ai,
          name: '',
          isConnected: true,
        ),
        TableSeatDto(
          seat: 2,
          kind: TableSeatKind.ai,
          name: '',
          isConnected: true,
        ),
        TableSeatDto(
          seat: 3,
          kind: TableSeatKind.human,
          name: 'Kratos',
          isConnected: true,
        ),
      ]);
      await tester.pump(const Duration(seconds: 3));

      // Then
      expect(tester.takeException(), isNull);
      final screen = Offset.zero & size;
      final played = [
        for (final side in ['me', 'left', 'across', 'right'])
          _rect(tester, find.byKey(Key('played-$side'))),
      ];
      for (var i = 0; i < played.length; i++) {
        expect(screen.contains(played[i].topLeft), isTrue);
        expect(screen.contains(played[i].bottomRight), isTrue);
        for (var j = i + 1; j < played.length; j++) {
          expect(
            _overlaps(played[i], played[j]),
            isFalse,
            reason: 'trick cards $i and $j overlap: ${played[i]} ${played[j]}',
          );
        }
      }
      final hand = find.byWidgetPredicate(
        (w) => w is CardWidget && !'${w.key}'.contains('played'),
      );
      expect(hand, findsNWidgets(6));
      for (final card in hand.evaluate()) {
        final r = tester.getRect(find.byWidget(card.widget));
        expect(
          r.bottom <= size.height && r.left >= 0 && r.right <= size.width,
          isTrue,
          reason: 'a hand card is off screen: $r',
        );
      }
      for (final name in ['Player 1', 'Player 2', 'Kratos']) {
        final label = _rect(tester, find.textContaining(name).first);
        for (final card in played) {
          expect(
            _overlaps(label, card),
            isFalse,
            reason: '$name overlaps a trick card',
          );
        }
      }
      await controller.setAutopilot(on: false);
    });
  }
}
