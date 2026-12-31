import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

class _FakeShuffler implements IShuffler {
  const _FakeShuffler();
  @override
  List<T> shuffle<T>(List<T> items) => [...items];
}

class _FakeSorter implements IHandSorter {
  const _FakeSorter();
  @override
  List<Card> sort(List<Card> hand) => hand;
}

void main() {
  final config = GameConfig.spitzer4();
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  final counter = PickCounter(config, trump);
  final judge = BuryJudge(config, trump, counter);

  test('the chop lesson skips a hand whose visible cards count less than '
      'the AI counts', () {
    // Given: the six kept count 29, but the AI counts 31 and chops
    final maker = ChopQuestionMaker(
      cards('7D JC JS AD 10D KD 9D 8D'),
      config.partnerCard,
      counter,
      judge,
      const _FakeSorter(),
      const _FakeShuffler(),
    );

    // When
    final questions = maker.make(2);

    // Then
    expect(questions, isEmpty);
  });

  test('the bury lesson says why the richer trump goes', () {
    // Given
    final maker = BuryQuestionMaker(
      cards('QC QS JC AD KD 9D 8D KC'),
      config.partnerCard,
      counter,
      judge,
      trump,
      const _FakeSorter(),
      const _FakeShuffler(),
      isClose: true,
    );

    // When
    final question = maker.make(1).single;

    // Then
    expect(question.options[question.answers.single], 'A♦ + K♣');
    expect(
      question.why,
      contains('Low trumps do nearly the same work, so bury the richest.'),
    );
  });

  group('a bury question', () {
    ChoiceQuestion ask(String hand, {required bool isClose}) =>
        BuryQuestionMaker(
          cards(hand),
          config.partnerCard,
          counter,
          judge,
          trump,
          const _FakeSorter(),
          const _FakeShuffler(),
          isClose: isClose,
        ).make(1).single;

    test('offers four pairs, whether basic or close', () {
      // When
      final basic = ask('QC 7D QS JH JS JC KS 9C', isClose: false);
      final close = ask('QC 7D QS JH JS AH KS 9C', isClose: true);

      // Then
      expect(basic.options, hasLength(4));
      expect(close.options, hasLength(4));
    });

    test('is not asked when too few pairs are clearly worse', () {
      // Given: with every trump down to the J♥, any two are nearly as good
      final maker = BuryQuestionMaker(
        cards('QC 7D QS QH QD JC JS JH'),
        config.partnerCard,
        counter,
        judge,
        trump,
        const _FakeSorter(),
        const _FakeShuffler(),
        isClose: true,
      );

      // When
      final questions = maker.make(1);

      // Then
      expect(questions, isEmpty);
    });

    test('with fail to bury, says to keep the trump and the ace', () {
      // When
      final why = ask('QC 7D QS JH JS AH KS 9C', isClose: true).why;

      // Then
      expect(why, contains('Keep your trump: they win tricks.'));
      expect(why, contains('Keep the A♥: an ace can win a trick'));
      expect(why, isNot(contains('bury the richest')));
    });

    test('with too little fail, says a trump has to go, and nothing about '
        'aces', () {
      // When
      final why = ask('QC QS JC AD KD 9D 8D KC', isClose: true).why;

      // Then
      expect(why, contains('so a trump has to go.'));
      expect(why, isNot(contains('an ace can win a trick')));
    });
  });
}
