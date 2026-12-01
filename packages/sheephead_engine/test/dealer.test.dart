import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/dealer.dart';
import 'package:sheephead_engine/src/seat_order.dart';
import 'package:test/test.dart';

import 'support/stacked_shuffler.dart';

void main() {
  final config = GameConfig.spitzer4();

  test('deals every player a full hand', () {
    final deal = Dealer(
      config,
      RandomShuffler(Random(1)),
      SeatOrder(config),
    ).deal(dealerIndex: 0);

    expect(deal.hands.map((hand) => hand.length), [6, 6, 6, 6]);
  });

  test('deals a two-card blind', () {
    final deal = Dealer(
      config,
      RandomShuffler(Random(1)),
      SeatOrder(config),
    ).deal(dealerIndex: 0);

    expect(deal.blind, hasLength(2));
  });

  test('accounts for every card in the deck exactly once', () {
    final deal = Dealer(
      config,
      RandomShuffler(Random(1)),
      SeatOrder(config),
    ).deal(dealerIndex: 0);

    final dealt = [...deal.hands.expand((hand) => hand), ...deal.blind];
    expect(dealt, hasLength(26));
    expect(dealt.toSet(), config.deckComposition.cards.toSet());
  });

  test('deals seat by seat from the shuffled order, blind last', () {
    final deal = Dealer(
      config,
      StackedShuffler([strongSeatOneDeal]),
      SeatOrder(config),
    ).deal(dealerIndex: 0);

    expect(deal.hands[1].first.label, 'Q♣');
    expect(deal.hands[3].last.label, 'A♥');
    expect(deal.blind.map((c) => c.label), ['9♦', '8♦']);
  });

  test('records who dealt', () {
    final deal = Dealer(
      config,
      RandomShuffler(Random(1)),
      SeatOrder(config),
    ).deal(dealerIndex: 2);

    expect(deal.dealerIndex, 2);
  });

  test('the same seed deals the same cards', () {
    final first = Dealer(
      config,
      RandomShuffler(Random(7)),
      SeatOrder(config),
    ).deal(dealerIndex: 0);
    final again = Dealer(
      config,
      RandomShuffler(Random(7)),
      SeatOrder(config),
    ).deal(dealerIndex: 0);

    expect(first.hands, again.hands);
  });

  test('different seeds shuffle differently', () {
    final deck = config.deckComposition.cards;
    expect(
      RandomShuffler(Random(1)).shuffle(deck),
      isNot(RandomShuffler(Random(2)).shuffle(deck)),
    );
  });
}
