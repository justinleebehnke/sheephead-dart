import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

List<TrickQuestion> _questions([int seed = 7]) => TrickQuestionMaker(
  GameConfig.spitzer4().deckComposition.cards,
  const FollowSuitRules(_trump),
  const TrickResolver(_trump),
  _trump,
  RandomShuffler(Random(seed)),
).make(10);

List<TrickPlay> _plays(TrickQuestion q) => [
  for (var i = 0; i < q.cards.length; i++)
    TrickPlay(playerIndex: i, card: q.cards[i]),
];

void main() {
  test('it makes the number of questions asked for, four cards each', () {
    // When
    final questions = _questions();

    // Then
    expect(questions.map((q) => q.cards.length), [
      for (var i = 0; i < 10; i++) 4,
    ]);
  });

  test('every kind of trick comes up', () {
    // When
    final reasons = {for (final q in _questions()) q.reason};

    // Then
    expect(reasons, TrickReason.values.toSet());
  });

  test('the winner is the card the game says takes the trick', () {
    // When
    final questions = _questions();

    // Then
    expect(
      questions.where(
        (q) => const TrickResolver(_trump).winner(_plays(q)) != q.winner,
      ),
      isEmpty,
    );
  });

  test('when nobody followed, the led fail card wins and no one else played '
      'its suit or trump', () {
    // When
    final alone = _questions().where(
      (q) => q.reason == TrickReason.nobodyFollowed,
    );

    // Then
    expect(
      alone.where(
        (q) =>
            q.winner != 0 ||
            q.cards
                .skip(1)
                .any((c) => _trump.isTrump(c) || c.suit == q.cards[0].suit),
      ),
      isEmpty,
    );
  });

  test('a trumped trick was led with fail and won by trump', () {
    // When
    final trumped = _questions().where((q) => q.reason == TrickReason.trumped);

    // Then
    expect(
      trumped.where(
        (q) => _trump.isTrump(q.cards[0]) || !_trump.isTrump(q.cards[q.winner]),
      ),
      isEmpty,
    );
  });

  test('any seat may lead', () {
    // When
    final leaders = {
      for (var seed = 0; seed < 10; seed++)
        for (final q in _questions(seed)) q.leader,
    };

    // Then
    expect(leaders, {0, 1, 2, 3});
  });

  test('every seed makes all the questions asked for', () {
    // When
    final counts = {
      for (var seed = 0; seed < 60; seed++) _questions(seed).length,
    };

    // Then
    expect(counts, {10});
  });
}
