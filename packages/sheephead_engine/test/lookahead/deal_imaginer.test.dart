import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _values = CardValues(_trump, TrickResolver(_trump));

/// Two hundred deals that fit [view].
List<ImaginedDealDto> _deals(PlayerViewDto view) {
  final so = soFar(view);
  final imaginer = DealImaginer(
    GameConfig.spitzer4(),
    _values,
    RandomShuffler(Random(7)),
  );
  return [for (var i = 0; i < 200; i++) ?imaginer.imagine(so)];
}

void main() {
  final opening = trickView(hand: 'QC AS KH 9H 9S 8D');

  test('every card lies somewhere exactly once', () {
    // When
    final deals = _deals(opening);

    // Then
    final deck = GameConfig.spitzer4().deckComposition.cards.toSet();
    expect(deals, hasLength(200));
    expect(
      deals.map((d) => {...d.hands.expand((h) => h), ...d.bury}),
      everyElement(deck),
    );
    expect(
      deals.map((d) => d.hands.map((h) => h.length)),
      everyElement([6, 6, 6, 6]),
    );
  });

  test('the player keeps their own hand', () {
    // When
    final deals = _deals(opening);

    // Then
    expect(deals.map((d) => d.hands[0]), everyElement(opening.hand));
  });

  test('nobody is dealt a suit they have shown out of', () {
    // When: the left player trumped a club
    final deals = _deals(
      trickView(hand: 'QC AS KH 9H 9S', history: ['9C 8D AC 10C']),
    );

    // Then: the K♣ is the only club left
    expect(deals, isNotEmpty);
    expect(
      deals.map((d) => d.hands[1]),
      everyElement(isNot(contains(card('KC')))),
    );
  });

  test('nobody is dealt trump after showing out of it', () {
    // When
    final deals = _deals(
      trickView(hand: 'QC AS KH 9H 9S', history: ['9D AC 8D 7D']),
    );

    // Then
    expect(deals, isNotEmpty);
    expect(deals.expand((d) => d.hands[1]).where(_trump.isTrump), isEmpty);
  });

  test('the J♦ is never in the bury unannounced', () {
    // When
    final deals = _deals(opening);

    // Then
    expect(deals.map((d) => d.bury), everyElement(isNot(contains(card('JD')))));
  });

  test('the picker\'s own bury stays as it is', () {
    // When
    final deals = _deals(
      trickView(hand: 'QC AS KH 9H 9S 8D', picker: 0, bury: '10S KS'),
    );

    // Then
    expect(deals.map((d) => d.bury), everyElement(cards('10S KS')));
  });

  test('a J♦ announced as buried is in the bury', () {
    // Given
    final so = soFar(opening);
    final announced = HandSoFarDto(
      players: so.players,
      declarer: so.declarer,
      picker: so.picker,
      isGoingAlone: true,
      isStolen: false,
      isPartnerCardBuried: true,
      isDoubles: false,
      hand: so.hand,
      legalCards: so.legalCards,
      trick: so.trick,
      history: so.history,
      unseen: so.unseen,
      cardsHeld: so.cardsHeld,
      shownOutOf: so.shownOutOf,
      shownOutOfTrump: so.shownOutOfTrump,
      knownBury: so.knownBury,
    );

    // When
    final deal = DealImaginer(
      GameConfig.spitzer4(),
      _values,
      RandomShuffler(Random(7)),
    ).imagine(announced);

    // Then
    expect(deal!.bury, contains(card('JD')));
  });
}
