import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

void main() {
  group('standard trump order', () {
    const evaluator = TrumpEvaluator(TrumpOrders.standard);

    test('has fourteen trump', () {
      expect(TrumpOrders.standard, hasLength(14));
    });

    test('the 7♦ is the lowest trump', () {
      expect(evaluator.trumpRank(card('7D')), 0);
    });

    test('the Q♠ outranks the 7♦', () {
      expect(
        evaluator.trumpRank(card('QS'))!,
        greaterThan(evaluator.trumpRank(card('7D'))!),
      );
    });

    test('the J♦ outranks the A♦', () {
      expect(
        evaluator.trumpRank(card('JD'))!,
        greaterThan(evaluator.trumpRank(card('AD'))!),
      );
    });

    test('a fail ace is not trump', () {
      expect(evaluator.isTrump(card('AC')), isFalse);
      expect(evaluator.trumpRank(card('AC')), isNull);
    });
  });

  group('spitzer trump order', () {
    const evaluator = TrumpEvaluator(TrumpOrders.spitzer);

    test('ranks every trump strictly below the one before it', () {
      final ranks = TrumpOrders.spitzer.map(evaluator.trumpRank).toList();
      expect(ranks, [13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]);
    });

    test('the 7♦ sits immediately behind the Q♣', () {
      expect(TrumpOrders.spitzer.take(2), cards('QC 7D'));
    });
  });

  group('fail rank', () {
    const evaluator = TrumpEvaluator(TrumpOrders.standard);

    test('runs ace, ten, king, nine, eight, seven', () {
      final ranks = cards('AC 10C KC 9C 8C 7C').map(evaluator.failRank);
      expect(ranks, [5, 4, 3, 2, 1, 0]);
    });
  });

  group('trick resolution under the standard order', () {
    const resolver = TrickResolver(TrumpEvaluator(TrumpOrders.standard));

    test('the Q♦ beats the 7♦, which wins under Spitzer instead', () {
      const spitzer = TrickResolver(TrumpEvaluator(TrumpOrders.spitzer));
      final trick = [
        TrickPlay(playerIndex: 0, card: card('QD')),
        TrickPlay(playerIndex: 1, card: card('7D')),
      ];
      expect(resolver.winner(trick), 0);
      expect(spitzer.winner(trick), 1);
    });

    test('a fail card off the led suit never beats the lead', () {
      expect(resolver.beats(card('AS'), card('9C'), card('9C')), isFalse);
    });

    test('a higher card of the led suit beats the lead', () {
      expect(resolver.beats(card('AC'), card('9C'), card('9C')), isTrue);
    });

    test('a card of the led suit beats an off-suit card', () {
      expect(resolver.beats(card('9C'), card('AS'), card('KC')), isTrue);
    });

    test('a fail card never wins a trump-led trick', () {
      expect(resolver.beats(card('AC'), card('AS'), card('QC')), isFalse);
    });
  });

  group('DeckComposition', () {
    test('the full deck has 32 distinct cards', () {
      expect(DeckComposition.full().cards.toSet(), hasLength(32));
    });

    test('the Spitzer deck has 26 distinct cards', () {
      expect(DeckComposition.spitzer().cards.toSet(), hasLength(26));
    });

    test('the Spitzer deck keeps 7♦ and 8♦', () {
      expect(DeckComposition.spitzer().cards, containsAll(cards('7D 8D')));
    });

    test('the Spitzer deck drops the fail 7s and 8s', () {
      for (final dropped in cards('7C 7S 7H 8C 8S 8H')) {
        expect(DeckComposition.spitzer().cards, isNot(contains(dropped)));
      }
    });
  });
}
