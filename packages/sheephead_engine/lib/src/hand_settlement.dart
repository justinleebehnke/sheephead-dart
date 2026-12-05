import 'game_config.dart';
import 'hand_settlement.interface.dart';
import 'trump_evaluator.interface.dart';

/// Points-only settlement, after the house payout table: each defender pays
/// (or receives) a base payout set by the picking side's card points and
/// tricks — picker and partner each take the other side of it, a lone picker
/// takes it from every defender, multiplied. A picker (or stealer) without a
/// trick also pays every other player the no-trick penalty. Sums to zero.
class HandSettlement implements IHandSettlement {
  const HandSettlement(this._config, this._trump);

  final GameConfig _config;
  final ITrumpEvaluator _trump;

  @override
  Settlement settle(SettlementInput input) {
    final perDefender =
        _basePayout(input) *
        (input.isDoubles ? 2 : 1) *
        (input.hasPartner ? 1 : _config.loneMultiplier);
    final penalty = input.declarerTricks == 0 ? _config.noTrickPenalty : 0;
    final others = _config.playerCount - 1;
    final defenders = _config.playerCount - (input.hasPartner ? 2 : 1);
    return (
      declarer:
          perDefender * (input.hasPartner ? 1 : defenders) - penalty * others,
      partner: input.hasPartner ? perDefender + penalty : null,
      defender: -perDefender + penalty,
      perDefender: perDefender,
    );
  }

  /// What each defender pays the picking side (negative: receives) in an
  /// undoubled 2v2 hand.
  int _basePayout(SettlementInput input) {
    final deckPoints = _config.deckComposition.cards.fold(
      0,
      (sum, c) => sum + _trump.cardPoints(c),
    );
    final schneider = deckPoints ~/ 4;
    final sidePoints = input.sidePoints;
    if (sidePoints * 2 > deckPoints) {
      if (input.sideTricks == input.allTricks) return 3;
      return sidePoints > deckPoints - schneider ? 2 : 1;
    }
    if (input.sideTricks == 0) return -6;
    return sidePoints > schneider ? -2 : -4;
  }
}
