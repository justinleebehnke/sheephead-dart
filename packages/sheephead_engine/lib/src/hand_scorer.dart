import 'game_config.dart';
import 'hand_outcome.dart';
import 'hand_scorer.interface.dart';
import 'master_game_state.dart';
import 'trump_evaluator.interface.dart';

/// Points-only settlement. Each defender wins or loses one unit; the picking
/// side splits the other side of that, a partner taking one unit and the
/// picker (or stealer) the rest — so every hand sums to zero.
class HandScorer implements IHandScorer {
  const HandScorer(this._config, this._trump);

  final GameConfig _config;
  final ITrumpEvaluator _trump;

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
    final isWon = sidePoints * 2 > deckPoints;
    final isNoTrickPenalty = !isWon && declarerTricks == 0;

    final unit =
        (isWon ? 1 : -1) *
        (state.isDoublesHand ? 2 : 1) *
        (isNoTrickPenalty ? _config.pickerNoTrickMultiplier : 1);
    final defenderCount = _config.playerCount - (partner == null ? 1 : 2);

    return HandOutcome(
      points: [
        for (var seat = 0; seat < _config.playerCount; seat++)
          if (seat == declarer)
            unit * (partner == null ? defenderCount : defenderCount - 1)
          else if (seat == partner)
            unit
          else
            -unit,
      ],
      pickingSideCardPoints: sidePoints,
      isNoTrickPenalty: isNoTrickPenalty,
    );
  }
}
