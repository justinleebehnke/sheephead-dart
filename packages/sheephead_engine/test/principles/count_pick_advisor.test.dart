import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

PlayerViewDto _view(String hand, {required int passes}) => PlayerViewDto(
  id: const PlayerId(0),
  hand: cards(hand),
  isMyTurnToAct: true,
  phase: const PickPhaseViewDto(),
  opponents: [
    for (var i = 1; i <= 3; i++)
      SeatedPlayer(
        id: PlayerId(i),
        seat: RelativeSeat.values[i - 1],
        isPassed: i <= passes,
        isDealer: false,
        isPicker: false,
        isGoingAlone: false,
      ),
  ],
);

AdviceDto _advise(String hand, {required int passes}) {
  final config = GameConfig.spitzer4();
  return CountPickAdvisor(
    PickCounter(config, TrumpEvaluator(config.trumpOrder)),
  ).advise(_view(hand, passes: passes))!;
}

bool _picks(String hand, {required int passes}) =>
    _advise(hand, passes: passes).command is PickCommandDto;

void main() {
  test('a hand that reaches the seat\'s number is picked: Q♥ J♣ 10♦ 9♦ A♣ '
      'counts 21, enough for first seat', () {
    // Then
    expect(_picks('QH JC 10D 9D AC KS', passes: 0), isTrue);
  });

  test('a hand short of the seat\'s number is passed: four plain trump '
      'count 20, short of first seat\'s 21', () {
    // Then
    expect(_picks('JS KD 9D 8D 9C KH', passes: 0), isFalse);
  });

  test('every seat has its own number: 21, 21, 16 and 14 for the dealer', () {
    // Given: Q♦ 8♦ J♣ A♠ 10♥ counts 17; Q♣ 9♦ A♠ counts 15
    const seventeen = 'QD 8D JC AS 10H KC';
    const fifteen = 'QC 9D AS 9C KH 9H';

    // Then
    expect(
      [
        for (var passes = 0; passes < 4; passes++)
          _picks(seventeen, passes: passes),
      ],
      [false, false, true, true],
    );
    expect(
      [
        for (var passes = 0; passes < 4; passes++)
          _picks(fifteen, passes: passes),
      ],
      [false, false, false, true],
    );
  });

  test('the top trump count extra: Q♣ 9, 7♦ and Q♠ 7 each', () {
    // Given: Q♣ Q♠ A♣ A♠ counts 9 + 7 + 1 + 1 = 18; 7♦ for Q♠ is the same
    // Then
    expect(_picks('QC QS AC AS 9H KH', passes: 2), isTrue);
    expect(_picks('QC 7D AC AS 9H KH', passes: 2), isTrue);
    expect(_picks('QC QS AC AS 9H KH', passes: 0), isFalse);
  });

  test('a fail ten counts like a fail ace; a fail king or nine counts '
      'nothing', () {
    // Given: four plain trump (20) and one fail ten: 21
    // Then
    expect(_picks('JS KD 9D 8D 10C KH', passes: 0), isTrue);
    expect(_picks('JS KD 9D 8D KC 9H', passes: 0), isFalse);
  });

  test('the J♦ counts −1, but −3 in second seat and −5 in third: picking '
      'with it means playing alone', () {
    // Given: 7♦ Q♠ A♦ A♥ 10♣ count 21; with the J♦ 20, 18, 16, 20
    const hand = '7D QS JD AD AH 10C';

    // Then
    expect(
      [for (var passes = 0; passes < 4; passes++) _picks(hand, passes: passes)],
      [false, false, true, true],
    );
  });

  test('the hint shows the count, card by card, and the seat\'s number', () {
    // When
    final advice = _advise('QH JC 10D 9D AC KS', passes: 1);

    // Then
    expect(advice.summary, 'Pick');
    expect(
      advice.reasons.first,
      'Your count is 21: Q♥ 5, J♣ 5, 10♦ 5, 9♦ 5, A♣ 1, K♠ 0.',
    );
    expect(advice.reasons[1], contains('second'));
    expect(advice.reasons[1], contains('21'));
  });

  test('a pass explains how far short the count falls', () {
    // When
    final advice = _advise('JS KD 9D 8D 9C KH', passes: 0);

    // Then
    expect(advice.summary, 'Pass');
    expect(advice.reasons[1], endsWith('you are 1 short.'));
  });

  test('even the dealer passes a count below 14: Q♠ J♥ A♣ counts 13', () {
    // Then
    expect(_picks('QS JH AC 9C KH 9H', passes: 3), isFalse);
  });

  test('the hint spells out the count to learn', () {
    // When
    final advice = _advise('QH JC 10D 9D AC KS', passes: 0);

    // Then
    expect(
      advice.reasons[2],
      'The count: every trump 5, the Q♣ 9, the 7♦ and Q♠ 7; the J♦ −1 '
      '(−3 in second seat, −5 in third), since with it you play alone; a '
      'fail ace or ten 1; anything else 0.',
    );
  });
}
