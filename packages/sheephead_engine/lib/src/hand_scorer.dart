import 'game_config.dart';
import 'hand_outcome.dart';
import 'hand_scorer.interface.dart';
import 'master_game_state.dart';
import 'seat_order.interface.dart';
import 'tricks_taken.dart';
import 'hand_settlement.interface.dart';
import 'trump_evaluator.interface.dart';

/// Points-only settlement, after the house payout table: each defender pays
/// (or receives) a base payout set by the picking side's card points and
/// tricks — picker and partner each take the other side of it, a lone picker
/// takes it from every defender, multiplied. A picker (or stealer) without a
/// trick also pays every other player the no-trick penalty. Every hand sums
/// to zero.
class HandScorer implements IHandScorer {
  const HandScorer(this._config, this._trump, this._order, this._settlement);

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final ISeatOrder _order;
  final IHandSettlement _settlement;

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
    final settled = _settlement.settle((
      sidePoints: sidePoints,
      sideTricks: sideTricks,
      allTricks: state.completedTricks.length,
      declarerTricks: declarerTricks,
      hasPartner: partner != null,
      isDoubles: state.isDoublesHand,
    ));

    return HandOutcome(
      points: [
        for (var seat = 0; seat < _config.seatCount; seat++)
          if (_order.isSittingOut(seat, dealer: state.dealerIndex))
            0
          else if (seat == declarer)
            settled.declarer
          else if (seat == partner)
            settled.partner!
          else
            settled.defender,
      ],
      pickingSideCardPoints: sidePoints,
      pickingSideTricks: sideTricks == 0
          ? TricksTaken.none
          : sideTricks == state.completedTricks.length
          ? TricksTaken.all
          : TricksTaken.some,
      isNoTrickPenalty: declarerTricks == 0,
      isTiedHand: sidePoints * 2 == deckPoints,
    );
  }
}
