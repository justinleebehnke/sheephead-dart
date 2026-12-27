import 'package:flutter_test/flutter_test.dart';
import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_web/src/refusal_text.dart';

const _refusal = RefusalText(TrumpEvaluator(TrumpOrders.spitzer));

void main() {
  test('a card of another suit: names the suit led', () {
    // Then
    expect(
      _refusal.text(
        const Card(Suit.spades, Rank.nine),
        lead: const Card(Suit.hearts, Rank.king),
      ),
      'Hearts were led, and you have a heart.',
    );
  });

  test('a queen of the suit led is trump, not that suit', () {
    // Then
    expect(
      _refusal.text(
        const Card(Suit.hearts, Rank.queen),
        lead: const Card(Suit.hearts, Rank.king),
      ),
      'Q♥ is trump. You still have a heart.',
    );
  });

  test('a trump of another suit: names the suit led', () {
    // Then
    expect(
      _refusal.text(
        const Card(Suit.spades, Rank.jack),
        lead: const Card(Suit.clubs, Rank.ace),
      ),
      'Clubs were led, and you have a club.',
    );
  });

  test('a fail card when a diamond was led: trump was led', () {
    // Then
    expect(
      _refusal.text(
        const Card(Suit.hearts, Rank.nine),
        lead: const Card(Suit.diamonds, Rank.nine),
      ),
      'Trump was led, and you have trump.',
    );
  });

  test('a fail card when a queen or jack was led: that card is trump', () {
    // Then
    expect(
      _refusal.text(
        const Card(Suit.spades, Rank.king),
        lead: const Card(Suit.spades, Rank.jack),
      ),
      'J♠ is trump, and you have trump.',
    );
  });

  test('every reason fits one line on a small phone (38 characters)', () {
    // Given
    final deck = GameConfig.spitzer4().deckComposition.cards;

    // When
    final long = {
      for (final lead in deck)
        for (final card in deck)
          if (_refusal.text(card, lead: lead) case final text
              when text.length > 38)
            text,
    };

    // Then
    expect(long, isEmpty);
  });
}
