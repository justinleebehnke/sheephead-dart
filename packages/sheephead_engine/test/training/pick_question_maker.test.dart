import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

final _config = GameConfig.spitzer4();
final _counter = PickCounter(_config, TrumpEvaluator(_config.trumpOrder));

List<PickQuestion> _questions(PickLevel level, [int seed = 7]) =>
    PickQuestionMaker(
      _config.deckComposition.cards,
      _counter,
      RandomShuffler(Random(seed)),
    ).make(level, 10);

/// How far the hand's count is past the line in [seat] (0 or more picks).
int _margin(List<Card> hand, int seat) =>
    hand.fold(0, (sum, c) => sum + _counter.value(c, seat)) -
    _counter.need(seat);

void main() {
  test('it makes the number of questions asked for, six cards each', () {
    // When
    final sizes = [for (final q in _questions(PickLevel.basic)) q.hand.length];

    // Then
    expect(sizes, List.filled(10, 6));
  });

  test('half the questions are picks and half are passes', () {
    // When
    final picks = _questions(PickLevel.basic).where((q) => q.isPick);

    // Then
    expect(picks, hasLength(5));
  });

  test('the answer is what the AI would do in the seat it is judged in', () {
    // When
    final questions = [
      for (final level in PickLevel.values) ..._questions(level),
    ];

    // Then
    expect(
      questions.where((q) => q.isPick != (_margin(q.hand, q.seat) >= 0)),
      isEmpty,
    );
  });

  test('a basic hand is a clear pick or pass from every seat', () {
    // When
    final questions = _questions(PickLevel.basic);

    // Then
    expect(
      questions.where(
        (q) => [0, 1, 2, 3].any(
          (seat) =>
              q.isPick ? _margin(q.hand, seat) < 4 : _margin(q.hand, seat) > -4,
        ),
      ),
      isEmpty,
    );
  });

  test('a basic hand hides the seat, the others show it', () {
    // When
    final shown = [
      for (final level in PickLevel.values)
        {for (final q in _questions(level)) q.isSeatShown},
    ];

    // Then
    expect(shown, [
      {false},
      {true},
      {true},
    ]);
  });

  test('an intermediate hand is decided by the seat, clearly', () {
    // When
    final questions = _questions(PickLevel.intermediate);

    // Then
    expect(
      questions.where((q) {
        final margins = [for (var s = 0; s < 4; s++) _margin(q.hand, s)];
        final isSplit = margins.any((m) => m >= 0) && margins.any((m) => m < 0);
        final m = _margin(q.hand, q.seat);
        return !isSplit || (m < 3 && m > -4);
      }),
      isEmpty,
    );
  });

  test('an advanced hand is within 2 of the line in its seat', () {
    // When
    final margins = [
      for (final q in _questions(PickLevel.advanced)) _margin(q.hand, q.seat),
    ];

    // Then
    expect(margins, everyElement(inInclusiveRange(-2, 2)));
  });

  test('the count and what the seat needs come with each question', () {
    // When
    final q = _questions(PickLevel.advanced).first;

    // Then
    expect((q.count - q.need, q.values.length), (_margin(q.hand, q.seat), 6));
  });

  test('every seed makes all the questions asked for, at every level', () {
    // When
    final counts = {
      for (var seed = 0; seed < 60; seed++)
        for (final level in PickLevel.values) _questions(level, seed).length,
    };

    // Then
    expect(counts, {10});
  });
}
