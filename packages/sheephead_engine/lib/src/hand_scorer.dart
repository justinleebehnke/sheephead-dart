import 'game_config.dart';
import 'hand_outcome.dart';
import 'hand_scorer.interface.dart';
import 'master_game_state.dart';
import 'seat_order.interface.dart';
import 'tricks_taken.dart';
import 'trump_evaluator.interface.dart';

/// Points-only settlement, after the house payout table: each defender pays
/// (or receives) a base payout set by the picking side's card points and
/// tricks — picker and partner each take the other side of it, a lone picker
/// takes it from every defender, multiplied. A picker (or stealer) without a
/// trick also pays every other player the no-trick penalty. Every hand sums
/// to zero.
class HandScorer implements IHandScorer {
  const HandScorer(this._config, this._trump, this._order);

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final ISeatOrder _order;

  @override
  HandOutcome score(MasterGameState state) {
    final isStolen = state.stealerIndex != null;
    final declarer = state.stealerIndex ?? state.pickerIndex!;
    final partner = isStolen ? null : state.partnerIndex;

    var sidePoints = 0;
    for (final card in state.buriedCards) {
      sidePoints += _trump.cardPoints(card);
    }
    var declarerTricks = 0;
    for (final trick in state.completedTricks) {
      if (trick.winnerIndex == declarer) declarerTricks++;
      if (trick.winnerIndex == declarer || trick.winnerIndex == partner) {
        sidePoints += trick.points;
      }
    }

    var deckPoints = 0;
    for (final card in _config.deckComposition.cards) {
      deckPoints += _trump.cardPoints(card);
    }
    final sideTricks = state.completedTricks
        .where((t) => t.winnerIndex == declarer || t.winnerIndex == partner)
        .length;
    final perDefender =
        _basePayout(
          sidePoints: sidePoints,
          deckPoints: deckPoints,
          sideTricks: sideTricks,
          allTricks: state.completedTricks.length,
        ) *
        (state.isDoublesHand ? 2 : 1) *
        (partner == null ? _config.loneMultiplier : 1);
    final isNoTrickPenalty = declarerTricks == 0;
    final penalty = isNoTrickPenalty ? _config.noTrickPenalty : 0;
    final others = _config.playerCount - 1;
    final defenderCount = _config.playerCount - (partner == null ? 1 : 2);

    return HandOutcome(
      points: [
        for (var seat = 0; seat < _config.seatCount; seat++)
          if (_order.isSittingOut(seat, dealer: state.dealerIndex))
            0
          else if (seat == declarer)
            perDefender * (partner == null ? defenderCount : 1) -
                penalty * others
          else if (seat == partner)
            perDefender + penalty
          else
            -perDefender + penalty,
      ],
      pickingSideCardPoints: sidePoints,
      pickingSideTricks: sideTricks == 0
          ? TricksTaken.none
          : sideTricks == state.completedTricks.length
          ? TricksTaken.all
          : TricksTaken.some,
      isNoTrickPenalty: isNoTrickPenalty,
      isTiedHand: sidePoints * 2 == deckPoints,
    );
  }

  /// What each defender pays the picking side (negative: receives) in an
  /// undoubled 2v2 hand.
  int _basePayout({
    required int sidePoints,
    required int deckPoints,
    required int sideTricks,
    required int allTricks,
  }) {
    final schneider = deckPoints ~/ 4;
    if (sidePoints * 2 > deckPoints) {
      if (sideTricks == allTricks) return 3;
      return sidePoints > deckPoints - schneider ? 2 : 1;
    }
    if (sideTricks == 0) return -6;
    return sidePoints > schneider ? -2 : -4;
  }
}
