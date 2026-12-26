import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

List<FollowQuestion> _questions([int seed = 7]) => FollowQuestionMaker(
  GameConfig.spitzer4().deckComposition.cards,
  const FollowSuitRules(_trump),
  _trump,
  const HandSorter(_trump),
  RandomShuffler(Random(seed)),
).make(10);

bool _isQueenOrJack(Card c) => c.rank == Rank.queen || c.rank == Rank.jack;

void main() {
  test('it makes the number of questions asked for', () {
    // Then
    expect(_questions(), hasLength(10));
  });

  test('every situation comes up', () {
    // When
    final reasons = {for (final q in _questions()) q.reason};

    // Then
    expect(reasons, FollowReason.values.toSet());
  });

  test('hands hold 3 to 6 cards, never the led card', () {
    // When
    final questions = _questions();

    // Then
    expect(
      questions.where(
        (q) =>
            q.hand.length < 3 || q.hand.length > 6 || q.hand.contains(q.lead),
      ),
      isEmpty,
    );
  });

  test('the legal cards are the ones the game allows', () {
    // When
    final questions = _questions();

    // Then
    expect(
      questions.where(
        (q) =>
            q.legal
                .toSet()
                .difference(
                  const FollowSuitRules(_trump).legalCards(q.hand, [
                    TrickPlay(playerIndex: 0, card: q.lead),
                  ]).toSet(),
                )
                .isNotEmpty ||
            q.legal.isEmpty,
      ),
      isEmpty,
    );
  });

  test('a queen-or-jack trap holds a Q or J of the led suit that may not '
      'follow it', () {
    // When
    final traps = _questions().where(
      (q) => q.reason == FollowReason.queenJackIsTrump,
    );

    // Then
    expect(
      traps.where(
        (q) => !q.hand.any(
          (c) =>
              _isQueenOrJack(c) &&
              c.suit == q.lead.suit &&
              !q.legal.contains(c),
        ),
      ),
      isEmpty,
    );
  });

  test(
    'when only a Q or J of the led suit is held, any card may be played',
    () {
      // When
      final traps = _questions().where(
        (q) => q.reason == FollowReason.onlyQueenJackOfSuit,
      );

      // Then
      expect(traps.where((q) => q.legal.length != q.hand.length), isEmpty);
    },
  );

  test('the hand is sorted as it is at the table', () {
    // Then
    expect(
      _questions().where(
        (q) => const HandSorter(_trump).sort(q.hand).join() != q.hand.join(),
      ),
      isEmpty,
    );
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
