import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

class _FakeTable implements ITimidTableReader {
  const _FakeTable({required this.timid});
  final bool timid;
  @override
  bool isTimid(PlayerViewDto view) => timid;
}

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

AdviceDto _advise(String hand, {required int passes, bool isTimid = false}) {
  final config = GameConfig.spitzer4();
  return CountPickAdvisor(
    PickCounter(config, TrumpEvaluator(config.trumpOrder)),
    config.partnerCard,
    _FakeTable(timid: isTimid),
  ).advise(_view(hand, passes: passes))!;
}

bool _picks(String hand, {required int passes}) =>
    _advise(hand, passes: passes).command is PickCommandDto;

void main() {
  test('a hand that reaches the seat\'s number is picked: Q♥ J♣ 10♦ 9♦ '
      'counts 20, enough for first seat', () {
    // Then
    expect(_picks('QH JC 10D 9D 9C KS', passes: 0), isTrue);
  });

  test('a hand short of the seat\'s number is passed: J♠ J♣ 10♦ 9♦ counts '
      '19, short of first seat\'s 20', () {
    // Then
    expect(_picks('JS JC 10D 9D 9C KH', passes: 0), isFalse);
  });

  test('every seat has its own number: 20, 20, 14 and 14 for the dealer', () {
    // Given: hands that count exactly 20, 19, 14 and 13
    const hands = [
      'QH JC 10D 9D 9C KS',
      'JS JC 10D 9D 9C KH',
      'QD 8D 9D KC 9C KH',
      'QC 9D KC 9C KH 9H',
    ];

    // Then
    expect(
      [
        for (final hand in hands)
          [
            for (var passes = 0; passes < 4; passes++)
              _picks(hand, passes: passes),
          ],
      ],
      [
        [true, true, true, true],
        [false, false, true, true],
        [false, false, true, true],
        [false, false, false, false],
      ],
    );
  });

  test('a fail ten can make the difference; a fail king cannot', () {
    // Given: J♠ J♣ 10♦ 9♦ count 19, one short of first seat's 20
    // Then
    expect(_picks('JS JC 10D 9D 10C KH', passes: 0), isTrue);
    expect(_picks('JS JC 10D 9D KC KH', passes: 0), isFalse);
  });

  test('with the J♦, the other five cards must count 23 first, 24 second, '
      '23 third and 15 as the dealer: picking with it means playing alone', () {
    // Given: five cards beside the J♦ that count 24, 23, 22, 15 and 14
    const hands = [
      '7D QS JD AD KD 10C',
      '7D QS JD AD KD 9C',
      '7D QS JD KD 9D 9C',
      'QH JC JD 9D 9C KH',
      'QH KD JD 9D 9C KH',
    ];

    // Then
    expect(
      [
        for (final hand in hands)
          [
            for (var passes = 0; passes < 4; passes++)
              _picks(hand, passes: passes),
          ],
      ],
      [
        [true, true, true, true],
        [true, false, true, true],
        [false, false, false, true],
        [false, false, false, true],
        [false, false, false, false],
      ],
    );
  });

  test('the hint shows the count, step by step, and the seat\'s number', () {
    // When
    final advice = _advise('QH JC 10D 9D AC KS', passes: 1);

    // Then
    expect(advice.summary, 'Pick');
    expect(
      advice.reasons.first,
      'Your count is 21: 4 trumps 20, Q♥ +1, 9♦ −1, A♣ +1.',
    );
    expect(advice.reasons[1], contains('second'));
    expect(advice.reasons[1], contains('20'));
  });

  test('a pass explains how far short the count falls', () {
    // When
    final advice = _advise('JS JC 10D 9D 9C KH', passes: 0);

    // Then
    expect(advice.summary, 'Pass');
    expect(advice.reasons[1], endsWith('you are 1 short.'));
  });

  test('holding the J♦, the hint gives the higher number and why', () {
    // When
    final advice = _advise('7D QS JD KD 9D 9C', passes: 0);

    // Then
    expect(
      advice.reasons[1],
      'In first seat you pick at 23 holding the J♦, since you would play '
      'alone: you are 1 short.',
    );
  });

  test('the hint spells out the count to learn', () {
    // When
    final advice = _advise('QH JC 10D 9D AC KS', passes: 0);

    // Then
    expect(
      advice.reasons[2],
      startsWith('The count: each trump 5, leaving out the J♦; then '),
    );
  });

  group('at a table that has shown it is timid', () {
    test('the late seats need as much as the early ones', () {
      // Given: Q♥ J♣ 10♦ 9♦ counts 20 and J♠ J♣ 10♦ 9♦ 19
      // Then
      for (var passes = 0; passes < 4; passes++) {
        expect(
          _advise('QH JC 10D 9D 9C KS', passes: passes, isTimid: true).command,
          isA<PickCommandDto>(),
        );
        expect(
          _advise('JS JC 10D 9D 9C KH', passes: passes, isTimid: true).command,
          isA<PassCommandDto>(),
        );
      }
    });

    test('the hint gives the number and says why it is higher', () {
      // When
      final advice = _advise('JS JC 10D 9D 9C KH', passes: 3, isTimid: true);

      // Then
      expect(
        advice.reasons[1],
        'As the last to choose you pick at 20: you are 1 short.',
      );
      expect(
        advice.reasons[2],
        'This table is timid: it has passed out hands or passed good ones. '
        'Their passes don\'t mean weak cards, so you need more than the usual '
        '14.',
      );
    });

    test('the hint says nothing of it when the number is the usual one', () {
      // When
      final advice = _advise('QH JC 10D 9D 9C KS', passes: 0, isTimid: true);

      // Then
      expect(advice.reasons, hasLength(3));
      expect(advice.reasons.join(), isNot(contains('timid')));
    });
  });
}
