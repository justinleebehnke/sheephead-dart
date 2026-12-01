import 'dart:math';

import '../../game_config.dart';
import '../../player_view.dto.dart';
import '../../trump_evaluator.interface.dart';
import 'blind_estimate.dto.dart';
import 'blind_estimator.interface.dart';
import 'seat_rule.interface.dart';

/// Deals the cards this player cannot see, over and over, keeping only the
/// deals in which every player who passed really would have passed — then
/// counts what lands in the blind. A pass is evidence: whoever passed is
/// unlikely to hold the strong cards, so those lean towards the blind.
class SamplingBlindEstimator implements IBlindEstimator {
  SamplingBlindEstimator(
    this._config,
    this._trump,
    this._seats,
    this._random, {
    this.samples = 400,
    this.maxDeals = 6000,
  });

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final ISeatRule _seats;
  final Random _random;
  final int samples;
  final int maxDeals;

  @override
  BlindEstimateDto estimate(PlayerViewDto view) {
    final unseen = [
      for (final card in _config.deckComposition.cards)
        if (!view.hand.contains(card)) card,
    ];
    // A sitting dealer is not among the opponents, but the view names them.
    final dealer = view.isIDealer
        ? view.id.value
        : view.opponents.where((o) => o.isDealer).firstOrNull?.id.value ??
              view.sittingOutId!.value;
    // Pick order runs round the table from the dealer's left; a sitting
    // dealer has no place in it.
    int position(int seat) => (seat - dealer - 1) % _config.seatCount;
    final others = [for (final o in view.opponents) o];

    var kept = 0;
    var partnerInBlind = 0;
    var trumpInBlind = 0;
    var twoTrump = 0;
    // The same counts ignoring the passes, in case no deal fits them.
    var dealt = 0;
    var anyPartner = 0;
    var anyTrump = 0;
    var anyTwo = 0;
    for (var deal = 0; deal < maxDeals && kept < samples; deal++) {
      unseen.shuffle(_random);
      final anyBlind = unseen.sublist(others.length * _config.handSize);
      final anyCount = anyBlind.where(_trump.isTrump).length;
      dealt++;
      if (anyBlind.contains(_config.partnerCard)) anyPartner++;
      anyTrump += anyCount;
      if (anyCount >= 2) anyTwo++;
      var isConsistent = true;
      for (var i = 0; i < others.length && isConsistent; i++) {
        if (!others[i].isPassed) continue;
        final hand = unseen.sublist(
          i * _config.handSize,
          (i + 1) * _config.handSize,
        );
        if (_seats.wouldPick(hand, position(others[i].id.value))) {
          isConsistent = false;
        }
      }
      if (!isConsistent) continue;
      kept++;
      final blind = unseen.sublist(others.length * _config.handSize);
      if (blind.contains(_config.partnerCard)) partnerInBlind++;
      final trump = blind.where(_trump.isTrump).length;
      trumpInBlind += trump;
      if (trump >= 2) twoTrump++;
    }

    if (kept == 0) {
      return BlindEstimateDto(
        partnerCardChance: anyPartner / dealt,
        expectedTrump: anyTrump / dealt,
        chanceOfTwoTrump: anyTwo / dealt,
      );
    }
    return BlindEstimateDto(
      partnerCardChance: partnerInBlind / kept,
      expectedTrump: trumpInBlind / kept,
      chanceOfTwoTrump: twoTrump / kept,
    );
  }
}
