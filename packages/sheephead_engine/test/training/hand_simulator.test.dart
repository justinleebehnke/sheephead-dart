import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

SimHand _play({int tricks = 3}) => HandSimulator(
  GameConfig.spitzer4().deckComposition.cards,
  const FollowSuitRules(_trump),
  const TrickResolver(_trump),
  const HandSorter(_trump),
  RandomShuffler(Random(3)),
).play(players: 4, handSize: 6, tricks: tricks);

void main() {
  test('each trick takes a card from every hand', () {
    // When
    final hand = _play();

    // Then
    expect(hand.hands.map((h) => h.length), [3, 3, 3, 3]);
  });

  test('each trick is led by the winner of the one before', () {
    // When
    final tricks = _play(tricks: 4).tricks;

    // Then
    expect(
      [for (var i = 1; i < tricks.length; i++) tricks[i].leader],
      [for (var i = 0; i < tricks.length - 1; i++) tricks[i].winner],
    );
  });

  test('the winner is the seat the game says takes the trick', () {
    // When
    final trick = _play(tricks: 1).tricks.single;

    // Then
    expect(
      trick.winner,
      const TrickResolver(_trump).winner([
        for (var i = 0; i < 4; i++)
          TrickPlay(playerIndex: (trick.leader + i) % 4, card: trick.cards[i]),
      ]),
    );
  });
}
