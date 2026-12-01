import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

void main() {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  const names = CardNames(CardValues(trump, TrickResolver(trump)));

  test('a card with no equal is named alone', () {
    expect(names.name(card('9S'), cards('9S KH AD')), 'the 9♠');
    expect(names.sameNote(card('9S'), cards('9S KH AD')), isNull);
  });

  test('fail cards of the same rank are named together, and said to be '
      'equal', () {
    expect(names.name(card('10S'), cards('10S 10H KC')), 'the 10♠ or the 10♥');
    expect(
      names.sameNote(card('10S'), cards('10S 10H KC')),
      'The 10♠ and the 10♥ are equal here: either will do.',
    );
  });

  test('three equal cards are all named', () {
    expect(
      names.name(card('9C'), cards('9C 9S 9H')),
      'the 9♣, the 9♠ or the 9♥',
    );
    expect(
      names.sameNote(card('9C'), cards('9C 9S 9H')),
      contains('any of them will do'),
    );
  });

  test('trump are never equal to each other', () {
    expect(names.name(card('JS'), cards('JS JH')), 'the J♠');
  });

  group('preferring among equal cards', () {
    const preferring = CardNames(
      CardValues(trump, TrickResolver(trump)),
      isShortSuitPreferred: true,
    );

    test('throws the one that leaves it out of a suit, and says why', () {
      // Given: the 9♠ is the only spade; hearts are longer.
      final choice = preferring.prefer(
        card('9H'),
        cards('9H 9S'),
        cards('9H KH 9S QC'),
      );

      // Then
      expect(choice.card, card('9S'));
      expect(choice.why, contains('last spade'));
    });

    test('with suits of the same length they really are equal', () {
      final choice = preferring.prefer(
        card('9H'),
        cards('9H 9S'),
        cards('9H KH 9S KS'),
      );
      expect(choice.card, card('9H'));
      expect(choice.why, isNull);
    });

    test('a card with no equal is kept, with nothing to explain', () {
      final choice = preferring.prefer(
        card('9H'),
        cards('9H KS'),
        cards('9H KS'),
      );
      expect(choice.card, card('9H'));
      expect(choice.why, isNull);
    });

    test('switched off, it keeps the principle\'s own card', () {
      final choice = names.prefer(
        card('9H'),
        cards('9H 9S'),
        cards('9H KH 9S'),
      );
      expect(choice.card, card('9H'));
      expect(choice.why, isNull);
    });
  });
}
