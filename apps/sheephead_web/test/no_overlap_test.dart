@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_protocol/sheephead_protocol.dart';
import 'package:sheephead_web/src/badge_strip.dart';
import 'package:sheephead_web/src/card_widget.dart';
import 'package:sheephead_web/src/game_client.interface.dart';
import 'package:sheephead_web/src/seat_tokens.dart';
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
  isCountingAidAllowed: true,
  phase: const TrickPlayPhaseViewDto(
    history: [
      TakenTrickDto(plays: [], winnerId: PlayerId(0), points: 21),
      TakenTrickDto(plays: [], winnerId: PlayerId(2), points: 104),
      TakenTrickDto(plays: [], winnerId: PlayerId(3), points: 0),
    ],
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
  isDoublesHand: true,
  isCutCardDoubles: true,
  queuedDoublesHands: 3,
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

/// This player to play last to a trick, holding both cards that may be
/// played and cards that may not.
final _toPlay = PlayerViewDto(
  id: _crowded.id,
  hand: _crowded.hand,
  opponents: _crowded.opponents,
  isMyTurnToAct: true,
  isCountingAidAllowed: true,
  phase: const TrickPlayPhaseViewDto(
    leadSuit: Suit.hearts,
    trick: [
      PlayedCardDto(playerId: PlayerId(1), card: Card(Suit.hearts, Rank.king)),
      PlayedCardDto(
        playerId: PlayerId(2),
        card: Card(Suit.diamonds, Rank.nine),
      ),
      PlayedCardDto(playerId: PlayerId(3), card: Card(Suit.hearts, Rank.ace)),
    ],
    legalCards: [Card(Suit.hearts, Rank.ten)],
  ),
  standings: _crowded.standings,
  handsRemaining: 16,
);

void main() {
  for (final size in const [Size(320, 480), Size(375, 560), Size(1268, 515)]) {
    testWidgets('at ${size.width.toInt()}×${size.height.toInt()}, the cards '
        'lifted after two wrong tries stay on screen, clear of the trick', (
      tester,
    ) async {
      // Given
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = TableController(
        _Client()..view = _toPlay,
        _NoAdvice(),
      );
      await tester.pumpWidget(
        MaterialApp(home: TableScreen(controller: controller)),
      );
      await tester.pump(const Duration(seconds: 3));

      // When
      await controller.play(const Card(Suit.hearts, Rank.jack));
      await controller.play(const Card(Suit.spades, Rank.nine));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Then
      expect(tester.takeException(), isNull);
      final played = [
        for (final side in ['left', 'across', 'right'])
          _rect(tester, find.byKey(Key('played-$side'))),
      ];
      final hand = find.byWidgetPredicate(
        (w) => w is CardWidget && _toPlay.hand.contains(w.card),
      );
      expect(hand, findsNWidgets(6));
      for (final card in hand.evaluate()) {
        final r = tester.getRect(find.byWidget(card.widget));
        expect(r.left >= 0 && r.right <= size.width, isTrue);
        expect(r.bottom <= size.height - badgeStrip + 0.5, isTrue);
        for (final other in played) {
          expect(_overlaps(r, other), isFalse);
        }
      }
      for (var i = 0; i < played.length; i++) {
        for (var j = i + 1; j < played.length; j++) {
          expect(_overlaps(played[i], played[j]), isFalse);
        }
      }
    });
  }

  // Phone screens as a browser leaves them: its own bars take some height.
  for (final size in const [
    Size(320, 480),
    Size(375, 560),
    Size(390, 700),
    Size(430, 800),
    Size(1600, 820),
    // A wide, short browser window (a laptop with bookmarks and tabs).
    Size(1268, 515),
  ]) {
    testWidgets('at ${size.width.toInt()}×${size.height.toInt()}, nothing on '
        'a crowded table overlaps or leaves the screen', (tester) async {
      // Given
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = _Client();
      final controller = TableController(client, _NoAdvice())
        ..toggleHandPoints();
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
          r.bottom <= size.height - badgeStrip + 0.5 &&
              r.left >= 0 &&
              r.right <= size.width,
          isTrue,
          reason: 'a hand card is off screen or under the badge: $r',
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
      // On a wide, short screen the trick staggers to keep its cards
      // readable.
      if (size.width > 1000 && size.height < 700) {
        expect(played.first.width, greaterThanOrEqualTo(45));
      }
      // Where there is room, cards are big.
      if (size.width > 1000 && size.height > 700) {
        expect(played.first.width, greaterThanOrEqualTo(90));
        final first = tester.getRect(
          find.byWidget(hand.evaluate().first.widget),
        );
        expect(first.width, greaterThanOrEqualTo(100));
      }
      // Every player who took a trick has a pile, with its points, clear of
      // the trick.
      final piles = find.byKey(const Key('trick-pile'));
      expect(piles, findsNWidgets(3));
      expect(find.text('104'), findsOneWidget);
      for (final pile in piles.evaluate()) {
        final r = tester.getRect(find.byWidget(pile.widget));
        expect(screen.contains(r.center), isTrue);
        for (final card in played) {
          expect(_overlaps(r, card), isFalse, reason: 'a pile overlaps');
        }
      }
      // A seat's words never shrink its tokens: the picker's role reads,
      // and tokens give way only a little, to a trick pile on a phone.
      expect(find.byKey(const Key('seat-role')), findsOneWidget);
      final tokenSize = size.height < 560 ? 36.0 : 44.0;
      for (final row in find.byType(TokenRow).evaluate()) {
        final r = tester.getRect(find.byWidget(row.widget));
        if (r.height == 0) continue;
        expect(
          r.height,
          greaterThanOrEqualTo(tokenSize * 2 / 3),
          reason: 'seat tokens shrank to ${r.height}',
        );
      }
      // A long name gives way: the score is never cut off.
      expect(find.text(' +24'), findsOneWidget);
      expect(find.text(' -12'), findsNWidgets(2));
      await controller.setAutopilot(on: false);
    });
  }
}
