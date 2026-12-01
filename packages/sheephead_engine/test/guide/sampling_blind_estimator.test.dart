import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

SeatedPlayer _opponent(int id, {bool passed = false, bool dealer = false}) =>
    SeatedPlayer(
      id: PlayerId(id),
      seat: RelativeSeat.left,
      isPassed: passed,
      isDealer: dealer,
      isPicker: false,
      isGoingAlone: false,
    );

/// The viewer sits in seat [me]; seat 0 deals unless the viewer does.
PlayerViewDto _view(String hand, {required int me, required int passes}) {
  final order = [for (var i = 1; i <= 3; i++) (0 + i) % 4];
  final passed = order.take(passes).toSet();
  return PlayerViewDto(
    id: PlayerId(me),
    hand: cards(hand),
    opponents: [
      for (var seat = 0; seat < 4; seat++)
        if (seat != me)
          _opponent(seat, passed: passed.contains(seat), dealer: seat == 0),
    ],
    isMyTurnToAct: true,
    isIDealer: me == 0,
    phase: const PickPhaseViewDto(),
  );
}

class _NobodyPicks implements ISeatRule {
  @override
  bool wouldPick(List<Card> hand, int position) => false;
}

void main() {
  final config = GameConfig.spitzer4();
  const trump = TrumpEvaluator(TrumpOrders.spitzer);

  SamplingBlindEstimator estimator(ISeatRule seats) => SamplingBlindEstimator(
    config,
    trump,
    seats,
    Random(7),
    samples: 3000,
    maxDeals: 60000,
  );

  const middlingHand = 'QH JS 9D 9C KS KH';

  test('with no passes to go on, the partner card is in the blind about one '
      'time in ten', () {
    // Given: 20 unseen cards, 2 of them in the blind.
    final view = _view(middlingHand, me: 1, passes: 0);

    // When
    final estimate = estimator(_NobodyPicks()).estimate(view);

    // Then
    expect(estimate.partnerCardChance, closeTo(0.10, 0.02));
  });

  test('after three passes the blind is likelier to hold trump', () {
    // Given
    final first = _view(middlingHand, me: 1, passes: 0);
    final dealer = _view(middlingHand, me: 0, passes: 3);
    final seats = GuideSeatRule(GuidePickPatterns(config, trump));

    // When
    final before = estimator(seats).estimate(first);
    final after = estimator(seats).estimate(dealer);

    // Then
    expect(after.expectedTrump, greaterThan(before.expectedTrump + 0.1));
    expect(after.chanceOfTwoTrump, greaterThan(before.chanceOfTwoTrump));
  });

  test('the partner card cannot be in the blind when the viewer holds it', () {
    final view = _view('JD KC 9S KS 9H KH', me: 0, passes: 3);

    final estimate = estimator(
      GuideSeatRule(GuidePickPatterns(config, trump)),
    ).estimate(view);

    expect(estimate.partnerCardChance, 0);
  });

  test('at a five-seat table the sitting dealer is found, and the estimate '
      'matches the same seats at four', () {
    // Given: seat 0 deals and sits; seats 1, 2, 3 passed; seat 4 decides.
    final five = PlayerViewDto(
      id: const PlayerId(4),
      hand: cards(middlingHand),
      opponents: [
        for (final seat in [1, 2, 3]) _opponent(seat, passed: true),
      ],
      isMyTurnToAct: true,
      phase: const PickPhaseViewDto(),
      sittingOutId: const PlayerId(0),
    );
    final four = _view(middlingHand, me: 0, passes: 3);
    final seats = GuideSeatRule(GuidePickPatterns(config, trump));
    final fiveSeats = SamplingBlindEstimator(
      GameConfig.spitzer4(seatCount: 5),
      trump,
      seats,
      Random(7),
      samples: 3000,
      maxDeals: 60000,
    );

    // When
    final atFive = fiveSeats.estimate(five);
    final atFour = estimator(seats).estimate(four);

    // Then
    expect(atFive.expectedTrump, closeTo(atFour.expectedTrump, 0.05));
  });
}
