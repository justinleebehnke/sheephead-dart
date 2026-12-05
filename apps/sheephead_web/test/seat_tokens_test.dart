@TestOn('vm')
library;

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/seat_tokens.dart';

SeatedPlayer _player({
  bool isDealer = false,
  bool isPicker = false,
  bool isGoingAlone = false,
  bool isPartnerCardBuried = false,
  bool isPartner = false,
  bool isStealer = false,
  bool isRobbed = false,
  bool isHoldingPartnerCard = false,
}) => SeatedPlayer(
  id: const PlayerId(1),
  seat: RelativeSeat.left,
  isPassed: false,
  isDealer: isDealer,
  isPicker: isPicker,
  isGoingAlone: isGoingAlone,
  isPartnerCardBuried: isPartnerCardBuried,
  isPartner: isPartner,
  isStealer: isStealer,
  isRobbed: isRobbed,
  isHoldingPartnerCard: isHoldingPartnerCard,
);

PlayerViewDto _me({
  bool isIPicker = false,
  bool isIGoingAlone = false,
  bool isIPartnerCardBuried = false,
}) => PlayerViewDto(
  id: const PlayerId(0),
  hand: const [],
  opponents: const [],
  isMyTurnToAct: false,
  phase: const TrickPlayPhaseViewDto(),
  isIDealer: true,
  isIPicker: isIPicker,
  isIGoingAlone: isIGoingAlone,
  isIPartnerCardBuried: isIPartnerCardBuried,
);

void main() {
  group('a seat shows', () {
    test('nothing, for a player who has done nothing of note', () {
      expect(tokensForSeat(_player()), isEmpty);
    });

    test('the dealer button', () {
      expect(tokensForSeat(_player(isDealer: true)), [SeatToken.dealer]);
    });

    test('the blind, for the picker, beside the dealer button', () {
      expect(tokensForSeat(_player(isDealer: true, isPicker: true)), [
        SeatToken.dealer,
        SeatToken.picker,
      ]);
    });

    test('the blind and an axe, for a chop', () {
      expect(tokensForSeat(_player(isPicker: true, isGoingAlone: true)), [
        SeatToken.chopped,
      ]);
    });

    test('the buried J♦, which is not a chop', () {
      expect(
        tokensForSeat(
          _player(
            isPicker: true,
            isGoingAlone: true,
            isPartnerCardBuried: true,
          ),
        ),
        [SeatToken.buriedJack],
      );
    });

    test('the J♦, for a partner once revealed', () {
      expect(tokensForSeat(_player(isPartner: true)), [SeatToken.partner]);
    });

    test('no J♦ when the table asks players to remember the partner '
        'themselves, as at a real table', () {
      expect(
        tokensForSeat(_player(isPartner: true), showsPartner: false),
        isEmpty,
      );
      expect(
        tokensForSeat(
          _player(isPicker: true, isHoldingPartnerCard: true),
          showsPartner: false,
        ),
        [SeatToken.picker],
      );
    });

    test('the blind and the J♦, for a picker shown to hold it', () {
      expect(
        tokensForSeat(_player(isPicker: true, isHoldingPartnerCard: true)),
        [SeatToken.picker, SeatToken.partner],
      );
    });

    test('a hand on the blind, for a stealer', () {
      expect(tokensForSeat(_player(isStealer: true)), [SeatToken.stole]);
    });

    test('a dotted blind, for a picker whose blind was stolen', () {
      expect(tokensForSeat(_player(isPicker: true, isRobbed: true)), [
        SeatToken.robbed,
      ]);
    });
  });

  group('the player\'s own seat shows', () {
    test('a chop as a chop', () {
      expect(tokensForSelf(_me(isIPicker: true, isIGoingAlone: true)), [
        SeatToken.dealer,
        SeatToken.chopped,
      ]);
    });

    test('the J♦ beside the blind, for a picker who holds it', () {
      final me = PlayerViewDto(
        id: const PlayerId(0),
        hand: const [Card(Suit.diamonds, Rank.jack)],
        opponents: const [],
        isMyTurnToAct: false,
        phase: const TrickPlayPhaseViewDto(),
        isIPicker: true,
      );
      expect(tokensForSelf(me), [SeatToken.picker, SeatToken.partner]);
    });

    test('a buried J♦ as buried', () {
      expect(
        tokensForSelf(
          _me(isIPicker: true, isIGoingAlone: true, isIPartnerCardBuried: true),
        ),
        [SeatToken.dealer, SeatToken.buriedJack],
      );
    });
  });

  test('every token has a meaning for the key', () {
    for (final token in SeatToken.values) {
      expect(token.meaning, isNotEmpty);
    }
  });

  testWidgets('tapping a token says what it means', (tester) async {
    // Given
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: TokenRow(tokens: [SeatToken.chopped])),
      ),
    );

    // When
    await tester.tap(find.byType(TokenIcon));
    await tester.pump(const Duration(milliseconds: 100));

    // Then
    expect(find.text(SeatToken.chopped.meaning), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a trick pile shows its points only when asked to', (
    tester,
  ) async {
    // When
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(children: [TrickPile(), TrickPile(points: 17)]),
        ),
      ),
    );

    // Then
    expect(find.byKey(const Key('pile-points')), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
  });

  test('a seat that passed says so while players pick', () {
    // When
    final role = seatRole(const [SeatToken.dealer], isPassed: true);

    // Then
    expect(role, 'Passed');
  });

  test('the picker is named under their name all hand', () {
    // When
    final role = seatRole(const [
      SeatToken.dealer,
      SeatToken.picker,
    ], isPassed: false);

    // Then
    expect(role, 'Picker');
  });

  test('a picker who went alone says so', () {
    // When
    final role = seatRole(const [SeatToken.chopped], isPassed: false);

    // Then
    expect(role, 'Picker · alone');
  });

  test('a seat with only the dealer chip says nothing more', () {
    // When
    final role = seatRole(const [SeatToken.dealer], isPassed: false);

    // Then
    expect(role, isNull);
  });

  test('passes show from the deal until the first card is played', () {
    // When
    final shown = [
      for (final phase in const <PhaseViewDto>[
        PickPhaseViewDto(),
        BuryPhaseViewDto(isChopAllowed: true),
        StealPhaseViewDto(),
        TrickPlayPhaseViewDto(),
      ])
        showsPasses(phase),
    ];

    // Then
    expect(shown, everyElement(isTrue));
  });

  test('passes go once the first card is played', () {
    // When
    final shown = showsPasses(
      const TrickPlayPhaseViewDto(
        trick: [
          PlayedCardDto(
            playerId: PlayerId(1),
            card: Card(Suit.clubs, Rank.queen),
          ),
        ],
      ),
    );

    // Then
    expect(shown, isFalse);
  });
}
