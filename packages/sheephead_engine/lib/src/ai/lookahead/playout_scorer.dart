import '../../game_config.dart';
import '../../hand_settlement.interface.dart';
import '../../taken_trick.dto.dart';
import '../../trump_evaluator.interface.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';
import 'playout_score.dto.dart';
import 'playout_scorer.interface.dart';

/// Settles with the game's own payout table.
class PlayoutScorer implements IPlayoutScorer {
  const PlayoutScorer(this._config, this._trump, this._settlement);

  final GameConfig _config;
  final ITrumpEvaluator _trump;
  final IHandSettlement _settlement;

  @override
  PlayoutScoreDto score(
    HandSoFarDto so,
    ImaginedDealDto deal,
    List<TakenTrickDto> tricks,
  ) {
    final partner = _partner(so, deal);
    final declarerId = so.players[so.declarer];
    final partnerId = partner == null ? null : so.players[partner];
    final taken = [
      for (final t in tricks)
        if (t.winnerId == declarerId || t.winnerId == partnerId) t,
    ];
    final buried = deal.bury.fold(0, (s, c) => s + _trump.cardPoints(c));
    final sidePoints = taken.fold(buried, (s, t) => s + t.points);
    final settled = _settlement.settle((
      sidePoints: sidePoints,
      sideTricks: taken.length,
      allTricks: tricks.length,
      declarerTricks: tricks.where((t) => t.winnerId == declarerId).length,
      hasPartner: partner != null,
      isDoubles: so.isDoubles,
    ));
    final allPoints = tricks.fold(buried, (s, t) => s + t.points);
    if (so.declarer == 0) {
      return PlayoutScoreDto(points: settled.declarer, cardPoints: sidePoints);
    }
    if (partner == 0) {
      return PlayoutScoreDto(points: settled.partner!, cardPoints: sidePoints);
    }
    return PlayoutScoreDto(
      points: settled.defender,
      cardPoints: allPoints - sidePoints,
    );
  }

  /// Whoever holds or has played the partner card, unless it is the picker
  /// or the picker plays alone.
  int? _partner(HandSoFarDto so, ImaginedDealDto deal) {
    if (so.isStolen || so.isGoingAlone) return null;
    final holder = deal.hands.indexWhere(
      (h) => h.contains(_config.partnerCard),
    );
    final seat = so.partnerCardSeat ?? holder;
    return seat < 0 || seat == so.declarer ? null : seat;
  }
}
