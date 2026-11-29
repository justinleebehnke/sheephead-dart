import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

void main() {
  final patterns = GuidePickPatterns(
    GameConfig.spitzer4(),
    const TrumpEvaluator(TrumpOrders.spitzer),
  );

  String? describe(String hand) => patterns.match(cards(hand))?.description;
  bool? isStrong(String hand) => patterns.match(cards(hand))?.isStrong;

  group('strong patterns', () {
    test('two of the top three trump', () {
      expect(describe('QC QS 9C 9S 9H KH'), 'two of the top three trump');
      expect(isStrong('QC QS 9C 9S 9H KH'), isTrue);
    });

    test('two of the top five, another trump and points to bury', () {
      expect(
        describe('QH QD 9D AC 9S 9H'),
        'two of the top five trump, another trump and points to bury',
      );
    });

    test('one of the top three, three other trump and points to bury', () {
      expect(
        describe('7D JS JH 8D 10C 9H'),
        'one of the top three trump, three other trump and points to bury',
      );
    });

    test('five middle-of-the-road trump', () {
      expect(describe('JS JH AD 10D KD 9C'), 'five middle-of-the-road trump');
    });
  });

  group('light patterns', () {
    test('two of the top five and another trump, nothing to bury', () {
      expect(
        describe('QH QD 9D 9C 9S 9H'),
        'two of the top five trump and another trump',
      );
      expect(isStrong('QH QD 9D 9C 9S 9H'), isFalse);
    });

    test('one of the top three and three other trump, nothing to bury', () {
      expect(
        describe('7D JS JH 8D 9C 9H'),
        'one of the top three trump and three other trump',
      );
    });

    test('four trump', () {
      expect(describe('JS JH AD 10D 9C 9H'), 'four trump');
    });
  });

  test('anything less is not worth picking', () {
    expect(describe('QD JH 9D AC 10S KH'), isNull);
  });

  group('bleeding trump', () {
    test('needs four trump including one of the top five', () {
      expect(patterns.canBleedTrump(cards('QD JH 9D 8D AC 10S')), isTrue);
    });

    test('four small trump cannot keep the lead', () {
      expect(patterns.canBleedTrump(cards('JH AD 9D 8D AC 10S')), isFalse);
    });

    test('a top card alone is not enough', () {
      expect(patterns.canBleedTrump(cards('QC JH 9D AC 10S KH')), isFalse);
    });
  });
}
