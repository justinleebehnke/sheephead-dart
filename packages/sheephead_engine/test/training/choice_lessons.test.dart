import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

final _config = GameConfig.spitzer4();
const _trump = TrumpEvaluator(TrumpOrders.spitzer);
final _counter = PickCounter(_config, _trump);
final _judge = BuryJudge(_config, _trump, _counter);
final _settlement = HandSettlement(_config, _trump);
final _rules = FastRules(_config, _trump);
const _jd = Card(Suit.diamonds, Rank.jack);

List<ChoiceQuestion> _questions(
  ChoiceLesson lesson, [
  int seed = 5,
  GameConfig? config,
]) {
  final drill = const TrainingFactory().choice(
    config ?? _config,
    RandomShuffler(Random(seed)),
    lesson,
  );
  final questions = <ChoiceQuestion>[];
  for (var q = drill.current; q != null; q = drill.current) {
    questions.add(q);
    drill.answer(q.answers.first);
  }
  return questions;
}

/// The cards of the option at [index], from its "A♠ + K♥" label.
List<String> _pair(ChoiceQuestion q, int index) =>
    q.options[index].split(' + ');

const _pickerNames = ['first', 'second', 'third'];

/// The seat a steal question says picked.
int _pickerSeat(ChoiceQuestion q) => _pickerNames.indexWhere(
  (n) => q.prompt.toLowerCase().startsWith('$n seat'),
);

int _sum(Iterable<Card> cards) =>
    cards.fold(0, (s, c) => s + _trump.cardPoints(c));

void main() {
  test('every lesson makes all its questions, whatever the seed', () {
    // When
    final short = [
      for (final lesson in ChoiceLesson.values)
        for (var seed = 0; seed < 30; seed++)
          if (_questions(lesson, seed).length != 10) '$lesson $seed',
    ];

    // Then
    expect(short, isEmpty);
  });

  test('every question has distinct options and a right one among them', () {
    // When
    final bad = [
      for (final lesson in ChoiceLesson.values)
        for (final q in _questions(lesson))
          if (q.options.toSet().length != q.options.length ||
              q.answers.isEmpty ||
              q.answers.any((a) => a < 0 || a >= q.options.length))
            '$lesson ${q.prompt}',
    ];

    // Then
    expect(bad, isEmpty);
  });

  test('the right bury is the one the AI scores best', () {
    // When
    final wrong = [
      for (final lesson in [ChoiceLesson.buryBasic, ChoiceLesson.buryClose])
        for (final q in _questions(lesson))
          if (_score(q, q.answers.first) <
              [
                for (var i = 0; i < q.options.length; i++) _score(q, i),
              ].reduce(max))
            q.options,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('a basic bury never has a close second choice', () {
    // When
    final close = [
      for (final q in _questions(ChoiceLesson.buryBasic))
        for (var i = 0; i < q.options.length; i++)
          if (!q.answers.contains(i) &&
              _score(q, q.answers.first) - _score(q, i) < 10)
            q.options,
    ];

    // Then
    expect(close, isEmpty);
  });

  test('a close bury offers a choice nearly as good', () {
    // When
    final clear = [
      for (final q in _questions(ChoiceLesson.buryClose))
        if (![
          for (var i = 0; i < q.options.length; i++)
            if (!q.answers.contains(i))
              _score(q, q.answers.first) - _score(q, i),
        ].any((gap) => gap < 10))
          q.options,
    ];

    // Then
    expect(clear, isEmpty);
  });

  test('the count lesson\'s answer is the AI\'s count', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.count))
        if (int.parse(q.options[q.answers.first]) !=
            q.rows.single.cards.fold(0, (s, c) => s + _counter.value(c)))
          q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('a card\'s value is the AI\'s count for it', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 5; seed++)
        for (final q in _questions(ChoiceLesson.cardValues, seed))
          if (q.rows.single.cards.single case final card
              when card != _jd &&
                  int.parse(q.options[q.answers.single]) !=
                      _counter.value(card))
            q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the J♦ asks what the other five cards must count, in its seat', () {
    // Given
    final questions = [
      for (var seed = 0; seed < 20; seed++)
        for (final q in _questions(ChoiceLesson.cardValues, seed))
          if (q.rows.single.cards.single == _jd) q,
    ];

    // When
    final wrong = [
      for (final q in questions)
        if (!q.prompt.contains('other five') ||
            int.parse(q.options[q.answers.single]) !=
                _counter.need(_seat(q.rows.single.label), [_jd]))
          q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
    expect({
      for (final q in questions) _seat(q.rows.single.label),
    }, containsAll([0, 1, 2]));
  });

  test('a card is explained by its steps, the J♦ by playing alone', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.cardValues))
        if (q.rows.single.cards.single case final card
            when !q.why.contains(
              card == _jd ? 'play alone' : _counter.workings([card]),
            ))
          q.why,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the J♦ is also explained by what passing is worth: a later picker '
      'makes its holder the partner', () {
    // When
    final missing = [
      for (final q in _questions(ChoiceLesson.cardValues))
        if (q.rows.single.cards.single == _jd &&
            !q.why.contains('someone after you may pick'))
          q.why,
    ];

    // Then
    expect(missing, isEmpty);
  });

  test('the whole-hand lesson always has a hand with the J♦', () {
    // When
    final without = [
      for (var seed = 0; seed < 20; seed++)
        if (!_questions(
          ChoiceLesson.count,
          seed,
        ).any((q) => q.rows.single.cards.contains(_jd)))
          seed,
    ];

    // Then
    expect(without, isEmpty);
  });

  test('the count lessons show the steps', () {
    // When
    final missing = [
      for (final lesson in [
        ChoiceLesson.count,
        ChoiceLesson.pickCount,
        ChoiceLesson.timidTable,
      ])
        for (final q in _questions(lesson))
          if (!q.why.contains(_counter.workings(q.rows.single.cards))) q.why,
    ];

    // Then
    expect(missing, isEmpty);
  });

  test('the timid-table lesson names the table, asks both kinds, and is '
      'graded by that table\'s number', () {
    // Given
    final questions = [
      for (var seed = 0; seed < 5; seed++)
        ..._questions(ChoiceLesson.timidTable, seed),
    ];

    // When
    final wrong = [
      for (final q in questions)
        if ((q.options[q.answers.single] == 'Pick') !=
            (_total(q) >= _tableNeed(q)))
          q.rows.single.label,
    ];

    // Then
    expect(wrong, isEmpty);
    expect(
      {
        for (final q in questions)
          RegExp('^(Bold|Timid) table').firstMatch(q.rows.single.label)?[1],
      },
      {'Bold', 'Timid'},
    );
  });

  test('the timid-table lesson asks hands the kind of table decides', () {
    // When
    final decided = [
      for (var seed = 0; seed < 5; seed++)
        _questions(ChoiceLesson.timidTable, seed).where((q) {
          final seat = _seat(q.rows.single.label);
          final hand = q.rows.single.cards;
          return _total(q) >= _counter.need(seat, hand) &&
              _total(q) < _counter.timidNeed(seat, hand);
        }).length,
    ];

    // Then: at least half of the ten
    expect(decided, everyElement(greaterThanOrEqualTo(5)));
  });

  test('pick or pass is the count against the seat\'s line', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 5; seed++)
        for (final q in _questions(ChoiceLesson.pickCount, seed))
          if ((q.answers.single == q.options.indexOf('Pick')) !=
              (q.rows.single.cards.fold(0, (s, c) => s + _counter.value(c)) >=
                  _counter.need(
                    _seat(q.rows.single.label),
                    q.rows.single.cards,
                  )))
            q.rows.single.label,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('pick or pass says how far over or short of the line the hand is', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.pickCount))
        if (!q.why.endsWith(_overOrShort(q))) q.why,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('pick or pass asks as many picks as passes', () {
    // When
    final picks = _questions(
      ChoiceLesson.pickCount,
    ).where((q) => q.options[q.answers.single] == 'Pick');

    // Then
    expect(picks, hasLength(5));
  });

  test('pick or pass calls the line our AI\'s, not the right answer', () {
    // When
    final whys = {for (final q in _questions(ChoiceLesson.pickCount)) q.why};

    // Then
    expect(whys, everyElement(contains('our AI')));
  });

  test('a chop is right exactly when the kept cards reach the AI\'s line', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.chop))
        if ((q.answers.first == 0) !=
            (_judge.chopCount(q.rows.single.cards) >=
                _judge.chopNeed(_pickSeat(q.rows.single.label))))
          q.rows.single.label,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('half the chop questions are chops', () {
    // When
    final chops = _questions(
      ChoiceLesson.chop,
    ).where((q) => q.answers.first == 0);

    // Then
    expect(chops, hasLength(5));
  });

  test('a trick\'s points add up to the answer', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.trickPoints))
        if (!_isMadeIt(q) &&
            int.parse(q.options[q.answers.first]) != _sum(q.rows.single.cards))
          q.rows.single.cards,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the picking side made it exactly when it has 61 or more', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.trickPoints))
        if (_isMadeIt(q) &&
            (q.answers.first == 0) !=
                (_sum(q.rows.expand((r) => r.cards)) >= 61))
          q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('a made-it question shows the two buried cards, never dealt', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.trickPoints))
        if (_isMadeIt(q) &&
            (q.rows.first.label != 'The bury' ||
                q.rows.first.cards.length != 2))
          q.rows.first.label,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('made-it questions show the tricks taken, numbered from 1, and are '
      'sometimes made and sometimes not', () {
    // When
    final madeIt = [
      for (var seed = 0; seed < 5; seed++)
        ..._questions(ChoiceLesson.trickPoints, seed).where(_isMadeIt),
    ];
    final taken = [
      for (final q in madeIt) ...q.rows.skip(1).map((r) => r.label),
    ];

    // Then
    expect(taken, contains('Trick taken 1'));
    expect(taken.where((l) => l == 'Trick taken 0'), isEmpty);
    expect(madeIt.map((q) => q.answers.first).toSet(), {0, 1});
  });

  test('the trump not yet seen are 14 less those played and held', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.trumpCount))
        if (q.prompt.startsWith('How many') &&
            int.parse(q.options[q.answers.first]) !=
                14 - q.rows.expand((r) => r.cards).where(_trump.isTrump).length)
          q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the card that gives a player away is the only fail card on the '
      'picker\'s trump lead', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(ChoiceLesson.partnerFind, seed))
          if (!_trump.isTrump(q.rows.single.cards.first) ||
              q.answers.length != 1 ||
              [
                    for (var i = 0; i < q.options.length; i++)
                      if (!_isTrumpLabel(q, i)) i,
                  ].join() !=
                  q.answers.join())
            q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the picker leads trump and a defender leads fail', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.leading))
        for (final a in q.answers)
          if (_isTrumpLabel(q, a) != q.prompt.startsWith('You picked'))
            q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('a schmear gives the fail card worth the most', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.schmear))
        for (final a in q.answers)
          if (_isTrumpLabel(q, a) ||
              _trump.cardPoints(_handCard(q, a)) <
                  q.rows.last.cards
                      .where((c) => !_trump.isTrump(c))
                      .map(_trump.cardPoints)
                      .reduce(max))
            q.options,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('going alone is right only when the fast rule and the AI\'s count '
      'both say so, and wrong only when neither does', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(ChoiceLesson.steal, seed))
          if (q.rows.single.cards case final hand)
            if ((q.answers.single == 0) != _rules.isAlone(hand) ||
                (q.answers.single == 0) !=
                    (hand.fold(0, (s, c) => s + _counter.stealValue(c)) >=
                        _counter.stealNeed(_pickerSeat(q))))
              q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('a steal question says who picked, and explains the AI\'s number for '
      'that seat', () {
    // Given
    final questions = [
      for (var seed = 0; seed < 5; seed++)
        ..._questions(ChoiceLesson.steal, seed),
    ];

    // When
    final wrong = [
      for (final q in questions)
        if (!q.why.contains(
          'our AI steals at ${_counter.stealNeed(_pickerSeat(q))} '
          'when ${_pickerNames[_pickerSeat(q)]} seat picked',
        ))
          q.why,
    ];

    // Then
    expect(wrong, isEmpty);
    expect({for (final q in questions) _pickerSeat(q)}, {0, 1, 2});
  });

  test('half the steal questions are steals, and the rest are tempting', () {
    // Given
    final questions = _questions(ChoiceLesson.steal);

    // When
    final declines = questions.where((q) => q.answers.single == 1);

    // Then
    expect(declines, hasLength(5));
    expect(
      declines.where(
        (q) => q.rows.single.cards.where(_trump.isTrump).length < 4,
      ),
      isEmpty,
    );
  });

  test('a steal question explains the J♦ exactly when it is in the hand', () {
    // Given
    final questions = [
      for (var seed = 0; seed < 5; seed++)
        for (final q in _questions(ChoiceLesson.steal, seed)) q,
    ];

    // When
    final wrong = [
      for (final q in questions)
        if (q.rows.single.cards.contains(_jd) !=
            q.why.contains('The J♦ counts 5 here'))
          q.why,
    ];

    // Then
    expect(wrong, isEmpty);
    expect(questions.any((q) => q.rows.single.cards.contains(_jd)), isTrue);
  });

  test('every scoring answer adds up to zero across the table', () {
    // When
    final wrong = [
      for (final lesson in [
        ChoiceLesson.scoringTwoVsTwo,
        ChoiceLesson.scoringAlone,
        ChoiceLesson.scoringDoubles,
        ChoiceLesson.scoringNoTrick,
      ])
        for (final q in _questions(lesson))
          if (_tableSum(q.options[q.answers.first]) != 0)
            q.options[q.answers.first],
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('every question offers at least two options', () {
    // When
    final bad = [
      for (final lesson in ChoiceLesson.values)
        for (final q in _questions(lesson))
          if (q.options.length < 2) '$lesson ${q.prompt}',
    ];

    // Then
    expect(bad, isEmpty);
  });

  test('every scoring answer is what the game pays for the hand described', () {
    // When
    final wrong = [
      for (final lesson in ChoiceLesson.values.where(
        (l) => l.name.startsWith('scoring'),
      ))
        for (var seed = 0; seed < 5; seed++)
          for (final q in _questions(lesson, seed))
            if (q.options[q.answers.first] != _expectedScore(q)) q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('a scoring hand is a real one: 0 points is no trick, 120 every '
      'trick, 91 or more at least 4 tricks', () {
    // When
    final wrong = [
      for (final lesson in ChoiceLesson.values.where(
        (l) => l.name.startsWith('scoring'),
      ))
        for (var seed = 0; seed < 5; seed++)
          for (final q in _questions(lesson, seed))
            if (_described(q) case final h
                when h.sidePoints < 0 ||
                    h.sidePoints > 120 ||
                    (h.sidePoints == 0) != (h.sideTricks == 0) ||
                    (h.sidePoints == 120) != (h.sideTricks == 6) ||
                    (h.sidePoints >= 91 && h.sideTricks < 4))
              q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('every hand-scoring question offers four choices', () {
    // When
    final short = [
      for (final lesson in [
        ChoiceLesson.scoringTwoVsTwo,
        ChoiceLesson.scoringAlone,
        ChoiceLesson.scoringDoubles,
        ChoiceLesson.scoringNoTrick,
      ])
        for (final q in _questions(lesson))
          if (q.options.length != 4) q.prompt,
    ];

    // Then
    expect(short, isEmpty);
  });

  test('a scoring answer explains the rule the lesson is about', () {
    // When
    final missing = [
      for (final (lesson, words) in [
        (ChoiceLesson.scoringAlone, 'three times'),
        (ChoiceLesson.scoringDoubles, 'twice'),
        (ChoiceLesson.scoringNoTrick, 'pay 4 to every other player'),
      ])
        for (final q in _questions(lesson))
          if (!q.why.contains(words)) lesson,
    ];

    // Then
    expect(missing, isEmpty);
  });

  test('the Leaster winner has the fewest points, among those with a trick '
      'unless a trickless win is allowed', () {
    // When
    final wrong = [
      for (final allowed in [false, true])
        for (var seed = 0; seed < 5; seed++)
          for (final q in _questions(
            ChoiceLesson.leaster,
            seed,
            GameConfig.spitzer4(isLeasterTricklessWinAllowed: allowed),
          ))
            if (q.options[q.answers.first] != _leasterWinner(q, allowed))
              q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('Leaster points add up to 120 less a blind of at most 22', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.leaster))
        if (_leasterScores(q).fold(0, (s, p) => s + p.$1) case final sum
            when sum < 98 || sum > 120)
          q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('only the player who showed out of trump is offered as having shown '
      'out', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 5; seed++)
        for (final q in _questions(ChoiceLesson.trumpCount, seed))
          if (q.prompt.startsWith('Who'))
            for (var i = 0; i < q.options.length; i++)
              if (_showedOut(q, q.options[i]) != q.answers.contains(i)) q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('counting and partner questions show at least one trick', () {
    // When
    final none = [
      for (final lesson in [ChoiceLesson.trumpCount, ChoiceLesson.partnerFind])
        for (final q in _questions(lesson))
          if (!q.rows.any((r) => r.label.startsWith('Trick'))) lesson,
    ];

    // Then
    expect(none, isEmpty);
  });

  test('a steal or lead question shows the hand to choose from', () {
    // When
    final missing = [
      for (final q in _questions(ChoiceLesson.steal))
        if (q.rows.length != 1) q.prompt,
      for (final q in _questions(ChoiceLesson.leading))
        if (q.rows.isEmpty) q.prompt,
    ];

    // Then
    expect(missing, isEmpty);
  });

  test('every hand is sorted as it is at the table', () {
    // Given: tricks and buries hold four cards at most, in play order
    const sorter = HandSorter(_trump);

    // When
    final unsorted = [
      for (final lesson in ChoiceLesson.values)
        for (var seed = 0; seed < 5; seed++)
          for (final q in _questions(lesson, seed))
            for (final row in q.rows)
              if (row.cards.length > 4 || row.label.startsWith('Your hand'))
                if (sorter.sort(row.cards).join() != row.cards.join())
                  '$lesson ${row.label}',
    ];

    // Then
    expect(unsorted, isEmpty);
  });

  test('the fast pick rule is asked only where the AI\'s count agrees', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(ChoiceLesson.pickFast, seed))
          if (q.rows.single case (:final label, :final cards))
            if ((q.answers.single == 0) != _rules.isPick(_seat(label), cards) ||
                (q.answers.single == 0) !=
                    (_total(q) >= _counter.need(_seat(label), cards)))
              q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the fast pick lesson asks five picks, five passes, and the J♦ '
      'twice', () {
    // When
    final questions = _questions(ChoiceLesson.pickFast);

    // Then
    expect(questions.where((q) => q.answers.single == 0), hasLength(5));
    expect(
      questions.where((q) => q.rows.single.cards.contains(_jd)),
      hasLength(2),
    );
  });

  test('a fast pick hand is within one trump of the line, and says its '
      'count', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(ChoiceLesson.pickFast, seed))
          if (q.rows.single case (:final label, :final cards))
            if (_rules.trumpsToPick(cards) case final trumps
                when (trumps - _rules.trumpsNeeded(_seat(label), cards)).abs() >
                        1 ||
                    !q.why.startsWith('You have $trumps trumps'))
              q.why,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the picker with the J♦ is secretly alone, with six top trump chops, '
      'and otherwise has a partner', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(ChoiceLesson.partnerRules, seed))
          if (q.prompt.startsWith('You picked'))
            if (q.rows.single.cards case final hand)
              if (q.options[q.answers.single] !=
                  (hand.contains(_jd)
                      ? 'Alone, and only I know it'
                      : _rules.isAlone(hand)
                      ? 'Chop: I go alone, and say so'
                      : 'With a secret partner'))
                q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('when someone else picked, the J♦ makes you the partner', () {
    // When
    final wrong = [
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(ChoiceLesson.partnerRules, seed))
          if (!q.prompt.startsWith('You picked'))
            if ((q.options[q.answers.single] == 'The picker\'s partner') !=
                q.rows.single.cards.contains(_jd))
              q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
  });

  test('the partner lesson never shows the same hand twice', () {
    // When
    final hands = {
      for (final q in _questions(ChoiceLesson.partnerRules))
        q.rows.single.cards.join(),
    };

    // Then
    expect(hands, hasLength(10));
  });

  test('a king is the schmear when there is no ace or ten to give', () {
    // When
    final kings = [
      for (final q in _questions(ChoiceLesson.schmear))
        if (q.options[q.answers.first].startsWith('K')) q,
    ];

    // Then
    expect(kings, hasLength(3));
  });
}

/// "3 to spare." or "2 short.", from the hand and seat a question shows.
String _overOrShort(ChoiceQuestion q) {
  final hand = q.rows.single.cards;
  final gap = _total(q) - _counter.need(_seat(q.rows.single.label), hand);
  return gap >= 0 ? '$gap to spare.' : '${-gap} short.';
}

int _total(ChoiceQuestion q) =>
    q.rows.single.cards.fold(0, (s, c) => s + _counter.value(c));

/// The number to pick at, at the kind of table the question names.
int _tableNeed(ChoiceQuestion q) {
  final (:label, :cards) = q.rows.single;
  return label.startsWith('Timid')
      ? _counter.timidNeed(_seat(label), cards)
      : _counter.need(_seat(label), cards);
}

bool _isMadeIt(ChoiceQuestion q) => q.prompt.contains('make it');

Card _byLabel(String label) =>
    _config.deckComposition.cards.firstWhere((c) => c.label == label);

int _score(ChoiceQuestion q, int index) => _judge.score([
  for (final l in _pair(q, index)) _byLabel(l),
], q.rows.single.cards);

Card _handCard(ChoiceQuestion q, int index) => _byLabel(q.options[index]);

bool _isTrumpLabel(ChoiceQuestion q, int index) =>
    _trump.isTrump(_handCard(q, index));

const _seatPhrases = [
  'first to choose',
  'second to choose',
  'third to choose',
  'the dealer',
];

int _seat(String label) => _seatPhrases.indexWhere((p) => label.endsWith(p));

int _pickSeat(String label) => [
  'first',
  'second',
  'third',
  'last',
].indexWhere((p) => label.startsWith('You picked $p '));

const _names = ['You', 'Left', 'Across', 'Right'];

/// Whether [name] played a fail card on a trump lead in the tricks shown.
bool _showedOut(ChoiceQuestion q, String name) {
  final seat = _names.indexOf(name);
  for (final row in q.rows.where((r) => r.label.startsWith('Trick'))) {
    final leader = _names.indexWhere((n) => row.label.endsWith('$n led'));
    if (!_trump.isTrump(row.cards.first)) continue;
    final card = row.cards[(seat - leader) % 4];
    if (!_trump.isTrump(card)) return true;
  }
  return false;
}

/// The sum of a score line such as "Picker +2 · Partner +2 · Defenders −2
/// each", counting each defender.
int _tableSum(String line) {
  var sum = 0;
  for (final part in line.split(' · ')) {
    final number = int.parse(
      part.split(' ')[1].replaceAll('+', '').replaceAll('−', '-'),
    );
    final defenders = line.contains('Partner') ? 2 : 3;
    sum += part.startsWith('Defenders') ? number * defenders : number;
  }
  return sum;
}

/// The hand a scoring question describes.
SettlementInput _described(ChoiceQuestion q) {
  final m = RegExp(
    r'took (\d+|-\d+) points and (every trick|no trick|(\d+) of 6 tricks)',
  ).firstMatch(q.prompt)!;
  final tricks = switch (m[2]) {
    'every trick' => 6,
    'no trick' => 0,
    _ => int.parse(m[3]!),
  };
  return (
    sidePoints: int.parse(m[1]!),
    sideTricks: tricks,
    allTricks: 6,
    declarerTricks: q.prompt.contains('personally took no trick') ? 0 : tricks,
    hasPartner: !q.prompt.contains('went alone'),
    isDoubles: q.prompt.contains('doubles hand'),
  );
}

String _signed(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');

/// What the game's own settlement says the answer to [q] is.
String _expectedScore(ChoiceQuestion q) {
  final s = _settlement.settle(_described(q));
  if (q.prompt.contains('each defender pay')) return _signed(s.perDefender);
  return [
    'Picker ${_signed(s.declarer)}',
    if (s.partner case final p?) 'Partner ${_signed(p)}',
    'Defenders ${_signed(s.defender)} each',
  ].join(' · ');
}

/// Each seat's (points, tricks) from a Leaster prompt.
List<(int, int)> _leasterScores(ChoiceQuestion q) => [
  for (final m in RegExp(r': (\d+) points, (\d+) tricks?').allMatches(q.prompt))
    (int.parse(m[1]!), int.parse(m[2]!)),
];

String _leasterWinner(ChoiceQuestion q, bool isTricklessAllowed) {
  final scores = _leasterScores(q);
  final eligible = [
    for (var s = 0; s < 4; s++)
      if (isTricklessAllowed || scores[s].$2 > 0) s,
  ];
  final fewest = eligible.map((s) => scores[s].$1).reduce(min);
  final lowest = eligible.where((s) => scores[s].$1 == fewest).toList();
  return lowest.length == 1 ? q.options[lowest.single] : q.options.last;
}
