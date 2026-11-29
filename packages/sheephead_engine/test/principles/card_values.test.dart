import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

void main() {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  const values = CardValues(trump, TrickResolver(trump));

  test('any trump has more power than any fail card', () {
    expect(values.power(card('8D')), greaterThan(values.power(card('AS'))));
    expect(values.power(card('QC')), greaterThan(values.power(card('7D'))));
  });

  test('points come first in cheapness, then power', () {
    expect(values.cheapest(cards('AS 9S QC')), card('9S'));
    expect(values.cheapest(cards('JD KD')), card('JD'));
  });

  test('weakest, strongest and richest', () {
    expect(values.weakest(cards('QC 8D AS')), card('AS'));
    expect(values.strongest(cards('QC 8D AS')), card('QC'));
    expect(values.richest(cards('AS 10S AD')), card('AS'));
  });

  test('trump rank and beats delegate to the trump order', () {
    expect(values.trumpRank(card('QC')), 13);
    expect(values.trumpRank(card('AS')), isNull);
    expect(values.beats(card('8D'), card('AS'), card('AS')), isTrue);
    expect(values.isTrump(card('JD')), isTrue);
    expect(values.points(card('10H')), 10);
  });
}
