import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

void main() {
  const rules = FollowSuitRules(TrumpEvaluator(TrumpOrders.spitzer));

  List<TrickPlay> ledWith(String lead) => [
    TrickPlay(playerIndex: 0, card: card(lead)),
  ];

  test('any card may lead', () {
    final hand = cards('QC AC 9S');
    expect(rules.legalCards(hand, const []), hand);
  });

  test('trump must follow a trump lead', () {
    final legal = rules.legalCards(cards('QC AC 8D'), ledWith('JH'));
    expect(legal, cards('QC 8D'));
  });

  test('the led fail suit must be followed', () {
    final legal = rules.legalCards(cards('QC AC 9C 9S'), ledWith('KC'));
    expect(legal, cards('AC 9C'));
  });

  test('a queen of the led suit is trump and does not follow it', () {
    final legal = rules.legalCards(cards('QC 9S'), ledWith('KC'));
    expect(legal, cards('QC 9S'));
  });

  test('a diamond lead is a trump lead', () {
    final legal = rules.legalCards(cards('JC AC'), ledWith('9D'));
    expect(legal, cards('JC'));
  });

  test('with no trump, anything may be played on a trump lead', () {
    final hand = cards('AC 9S');
    expect(rules.legalCards(hand, ledWith('QC')), hand);
  });

  test('with none of the led suit, anything may be played', () {
    final hand = cards('QC 9S');
    expect(rules.legalCards(hand, ledWith('AH')), hand);
  });

  test('only the lead decides what must be followed', () {
    final trick = [
      TrickPlay(playerIndex: 0, card: card('AH')),
      TrickPlay(playerIndex: 1, card: card('QC')),
    ];
    expect(rules.legalCards(cards('8D 9H'), trick), cards('9H'));
  });
}
