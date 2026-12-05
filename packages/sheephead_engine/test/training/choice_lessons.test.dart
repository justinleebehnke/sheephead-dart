import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

final _config = GameConfig.spitzer4();
const _trump = TrumpEvaluator(TrumpOrders.spitzer);
final _counter = PickCounter(_config, _trump);
final _judge = BuryJudge(_config, _trump, _counter);
const _jd = Card(Suit.diamonds, Rank.jack);

List<ChoiceQuestion> _questions(ChoiceLesson lesson, [int seed = 5]) {
  final drill = const TrainingFactory().choice(
    _config,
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
            q.rows.single.cards.fold(
              0,
              (s, c) => s + _counter.value(c, _seat(q.rows.single.label)),
            ))
          q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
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
        if (q.rows.length == 1 &&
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
        if (q.rows.length != 1 &&
            (q.answers.first == 0) !=
                (_sum(q.rows.expand((r) => r.cards)) >= 61))
          q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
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

  test('the player who cannot be the partner played fail on a trump lead', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.partnerFind))
        if (!_showedOut(q, q.options[q.answers.first])) q.rows,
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

  test('a steal is right exactly when the hand reaches the AI\'s count', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.steal))
        if (q.rows.isNotEmpty &&
            (q.answers.first == 0) !=
                (q.rows.single.cards.fold(
                      0,
                      (s, c) => s + _counter.value(c, 0),
                    ) >=
                    _counter.stealNeed()))
          q.rows,
    ];

    // Then
    expect(wrong, isEmpty);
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

  test('partner-rule questions about holding the J♦ show it in the hand', () {
    // When
    final wrong = [
      for (final q in _questions(ChoiceLesson.partnerRules))
        if (q.prompt.contains('you hold the J♦') ||
            q.prompt.contains('you keep the J♦') ||
            q.prompt.contains('bury the J♦'))
          if (!q.rows.single.cards.contains(_jd)) q.prompt,
    ];

    // Then
    expect(wrong, isEmpty);
  });
}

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
