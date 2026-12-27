import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

void main() {
  final config = GameConfig.spitzer4();
  final counter = PickCounter(config, TrumpEvaluator(config.trumpOrder));

  List<int> values(String hand) => [
    for (final c in cards(hand)) counter.value(c),
  ];

  test('the best trump counts 9 and the next two 7', () {
    // Then
    expect(values('QC 7D QS'), [9, 7, 7]);
  });

  test('a red queen counts 6, more than any jack or small diamond', () {
    // Then
    expect(values('QH QD'), [6, 6]);
  });

  test('a jack counts 5, and so do the A♦ and 10♦', () {
    // Then
    expect(values('JC JS JH AD 10D'), [5, 5, 5, 5, 5]);
  });

  test('the K♦, 9♦ and 8♦ count 4', () {
    // Then
    expect(values('KD 9D 8D'), [4, 4, 4]);
  });

  test('a fail ace or ten counts 1, any other fail nothing', () {
    // Then
    expect(values('AC 10S KH 9C'), [1, 1, 0, 0]);
  });

  test('where the 7♦ is an ordinary diamond, it counts 4 and the Q♥ is '
      'among the top three', () {
    // Given: a standard trump order, without the Spitzer
    final order = [...cards('QC QS QH QD JC JS JH JD AD 10D KD 9D 8D 7D')];
    final standard = PickCounter(
      GameConfig(
        playerCount: config.playerCount,
        seatCount: config.seatCount,
        handSize: config.handSize,
        blindSize: config.blindSize,
        roundsPerGame: config.roundsPerGame,
        deckComposition: config.deckComposition,
        trumpOrder: order,
        isStealTheBlindEnabled: config.isStealTheBlindEnabled,
      ),
      TrumpEvaluator(order),
    );

    // Then
    expect(
      [for (final c in cards('QC QS QH QD 7D')) standard.value(c)],
      [9, 7, 7, 6, 4],
    );
  });

  test('the J♦ is left out of the count toward picking', () {
    // Then
    expect(values('JD'), [0]);
  });

  test('a seat needs 20, 20, 14 and 14; holding the J♦, which means playing '
      'alone, 23, 24, 23 and 15', () {
    // Then
    expect(
      [
        for (final hand in ['QC', 'QC JD'])
          [for (var s = 0; s < 4; s++) counter.need(s, cards(hand))],
      ],
      [
        [20, 20, 14, 14],
        [23, 24, 23, 15],
      ],
    );
  });

  test('at a timid table the late seats need as much as the early ones, and '
      'the dealer with the J♦ 21', () {
    // Then
    expect(
      [
        for (final hand in ['QC', 'QC JD'])
          [for (var s = 0; s < 4; s++) counter.timidNeed(s, cards(hand))],
      ],
      [
        [20, 20, 20, 20],
        [23, 24, 23, 21],
      ],
    );
  });

  test('the workings are the trumps at 5 each, then every extra', () {
    // Then
    expect(
      counter.workings(cards('QH JC 10D 9D AC KS')),
      '4 trumps 20, Q♥ +1, 9♦ −1, A♣ +1',
    );
  });

  test('the workings leave out the J♦ and say so', () {
    // Then
    expect(
      counter.workings(cards('JD QS JH AD 9D AS')),
      '4 trumps besides the J♦ 20, Q♠ +2, 9♦ −1, A♠ +1',
    );
  });

  test('the workings of one trump, and of none', () {
    // Then
    expect(
      [counter.workings(cards('QC')), counter.workings(cards('AC KS'))],
      ['1 trump 5, Q♣ +4', 'no trumps 0, A♣ +1'],
    );
  });

  test('the scale is the steps to count by', () {
    // Then
    expect(
      counter.scale(),
      'The count: each trump 5, leaving out the J♦; then the Q♣ +4, the 7♦ '
      'and Q♠ +2, any other queen +1, a fail ace or ten +1, the K♦, 9♦ and '
      '8♦ −1. Holding the J♦ you would play alone, so you need more: 23, 24, '
      '23 or 15 by seat.',
    );
  });

  test('toward stealing, the J♦ is a jack like any other: the stealer plays '
      'alone with or without it', () {
    // Then
    expect(counter.stealValue(card('JD')), 5);
  });

  test('toward stealing, every other card counts as it does for picking', () {
    // Given
    final others = config.deckComposition.cards.where((c) => c != card('JD'));

    // Then
    expect(
      [for (final c in others) counter.stealValue(c)],
      [for (final c in others) counter.value(c)],
    );
  });

  test('the later the picker chose, the less it takes to steal: 35 from the '
      'first seat, 34 from the second, 33 from the third', () {
    // Then
    expect(
      [for (var seat = 0; seat < 3; seat++) counter.stealNeed(seat)],
      [35, 34, 33],
    );
  });

  test('the steal scale says the J♦ is an ordinary jack here', () {
    // Then
    expect(
      counter.stealScale(),
      'The count: each trump 5, the J♦ too (a stealer is alone anyway); then '
      'the Q♣ +4, the 7♦ and Q♠ +2, any other queen +1, a fail ace or ten '
      '+1, the K♦, 9♦ and 8♦ −1.',
    );
  });
}
