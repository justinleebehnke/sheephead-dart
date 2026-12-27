@TestOn('vm')
library;

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/card_guide.dart';
import 'package:sheephead_web/src/card_widget.dart';

const _qc = Card(Suit.clubs, Rank.queen);
const _sevenD = Card(Suit.diamonds, Rank.seven);
const _eightD = Card(Suit.diamonds, Rank.eight);
const _aceH = Card(Suit.hearts, Rank.ace);
const _nineH = Card(Suit.hearts, Rank.nine);

PlayerViewDto _view(PhaseViewDto phase, {List<Card> hand = const []}) =>
    PlayerViewDto(
      id: const PlayerId(0),
      hand: hand,
      opponents: const [],
      isMyTurnToAct: false,
      phase: phase,
    );

void main() {
  group('the trump star', () {
    Future<void> show(WidgetTester tester, Card card, {required bool isOn}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: CardGuideScope(isOn: isOn, child: CardWidget(card)),
            ),
          ),
        );

    testWidgets('marks a trump with the card guide on', (tester) async {
      // When
      await show(tester, _qc, isOn: true);

      // Then
      expect(find.text('★'), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('trump')), findsOneWidget);
    });

    testWidgets('never marks a fail card', (tester) async {
      // When
      await show(tester, _aceH, isOn: true);

      // Then
      expect(find.text('★'), findsNothing);
    });

    testWidgets('is not shown, or read aloud, with the guide off', (
      tester,
    ) async {
      // When
      await show(tester, _qc, isOn: false);

      // Then
      expect(find.text('★'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('trump')), findsNothing);
    });
  });

  group('strength', () {
    test('the Q♣ is the strongest card', () {
      // Then
      expect(cardStrength(_qc), 18);
    });

    test('every trump beats every fail card', () {
      // Then: the lowest trump sits just above the highest fail card.
      expect(cardStrength(_eightD), 5);
      expect(cardStrength(_aceH), 4);
    });

    test('a fail suit runs from its ace down to its nine', () {
      // Then
      expect(cardStrength(_nineH), 1);
    });
  });

  test('a card is worth its points', () {
    // Then
    expect(cardPoints(_qc), 3);
    expect(cardPoints(_aceH), 11);
  });

  group('highest card still out', () {
    test('is the top trump nobody has played yet', () {
      // Given
      final view = _view(
        TrickPlayPhaseViewDto(
          trick: const [PlayedCardDto(playerId: PlayerId(1), card: _qc)],
        ),
      );

      // Then
      expect(highestCardOut(view), _sevenD);
    });

    test('counts tricks already taken this hand', () {
      // Given
      final view = _view(
        const TrickPlayPhaseViewDto(
          history: [
            TakenTrickDto(
              plays: [
                PlayedCardDto(playerId: PlayerId(1), card: _qc),
                PlayedCardDto(playerId: PlayerId(2), card: _sevenD),
              ],
              winnerId: PlayerId(1),
              points: 3,
            ),
          ],
        ),
      );

      // Then
      expect(highestCardOut(view), const Card(Suit.spades, Rank.queen));
    });

    test('is only shown while cards are being played', () {
      // Then
      expect(highestCardOut(_view(const PickPhaseViewDto())), isNull);
    });
  });
}
