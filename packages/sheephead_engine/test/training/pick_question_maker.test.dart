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

/// How far [hand]'s count is past the line in [seat] (0 or more picks).
int _margin(List<Card> hand, int seat) =>
    hand.fold(0, (sum, c) => sum + _counter.value(c, seat)) -
    _counter.need(seat);

/// The margins of a question's hands, safest first as the AI ranks them.
List<int> _ranked(PickQuestion q) => [
  for (final i in q.safestFirst) _margin(q.hands[i].hand, q.hands[i].seat),
];

void main() {
  test('it makes the questions asked for, two six-card hands each', () {
    // When
    final sizes = {
      for (final q in _questions(PickLevel.basic))
        for (final h in q.hands) (q.hands.length, h.hand.length),
    };

    // Then
    expect(sizes, {(2, 6)});
  });

  test('safest first is the AI count past the line, highest first', () {
    // When
    final unordered = [
      for (final level in PickLevel.values)
        for (final q in _questions(level))
          if (!(_ranked(q)[0] > _ranked(q)[1])) q,
    ];

    // Then
    expect(unordered, isEmpty);
  });

  test('basic hands are far apart, in the same order from every seat', () {
    // When
    final bad = [
      for (final q in _questions(PickLevel.basic))
        for (var seat = 0; seat < 4; seat++)
          if (_margin(q.hands[q.safestFirst[0]].hand, seat) -
                  _margin(q.hands[q.safestFirst[1]].hand, seat) <
              4)
            q,
    ];

    // Then
    expect(bad, isEmpty);
  });

  test('basic hides the seat; the other levels show it', () {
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

  test('intermediate hands sit in two seats, and the seat changes the '
      'order', () {
    // When
    final bad = [
      for (final q in _questions(PickLevel.intermediate))
        if ({for (final h in q.hands) h.seat}.length != 2 ||
            _sameOrderIgnoringSeat(q))
          q,
    ];

    // Then
    expect(bad, isEmpty);
  });

  test('advanced hands are all within 3 of the line, in one seat', () {
    // When
    final qs = _questions(PickLevel.advanced);

    // Then
    expect([
      for (final q in qs) ..._ranked(q),
    ], everyElement(inInclusiveRange(-3, 3)));
    expect(
      {
        for (final q in qs) {for (final h in q.hands) h.seat}.length,
      },
      {1},
    );
  });

  test('a close call can sit a full 3 from the line', () {
    // When
    final margins = {
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(PickLevel.advanced, seed)) ..._ranked(q),
    };

    // Then
    expect(margins.intersection({-3, 3}), isNotEmpty);
  });

  test('each hand comes with its count, card by card, and its seat need', () {
    // When
    final h = _questions(PickLevel.advanced).first.hands.first;

    // Then
    expect((h.count - h.need, h.values.length), (_margin(h.hand, h.seat), 6));
  });

  test('every seed makes all the questions asked for, at every level', () {
    // When
    final counts = {
      for (var seed = 0; seed < 40; seed++)
        for (final level in PickLevel.values) _questions(level, seed).length,
    };

    // Then
    expect(counts, {10});
  });
}

/// Ranking by raw count (as if every hand sat in seat 0) gives the same
/// order as ranking by margin in their own seats.
bool _sameOrderIgnoringSeat(PickQuestion q) {
  int raw(int i) => q.hands[i].hand.fold(0, (s, c) => s + _counter.value(c, 0));
  final byRaw = [0, 1]..sort((a, b) => raw(b).compareTo(raw(a)));
  return byRaw.join() == q.safestFirst.join() || raw(0) == raw(1);
}
