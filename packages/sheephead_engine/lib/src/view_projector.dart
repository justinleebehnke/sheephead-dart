import 'card.dart';
import 'card_play_rules.interface.dart';
import 'game_config.dart';
import 'master_game_state.dart';
import 'phase_view.dto.dart';
import 'played_card.dto.dart';
import 'player_id.dart';
import 'player_score.dart';
import 'player_view.dto.dart';
import 'relative_seat.dart';
import 'seated_player.dart';
import 'taken_trick.dto.dart';
import 'trick_play.dart';
import 'trump_evaluator.interface.dart';
import 'view_projector.interface.dart';

class ViewProjector implements IViewProjector {
  const ViewProjector(this._config, this._playRules, this._trump);

  final GameConfig _config;
  final ICardPlayRules _playRules;
  final ITrumpEvaluator _trump;

  @override
  PlayerViewDto project(MasterGameState state, PlayerId viewer) {
    final me = viewer.value;
    final hand = me < state.hands.length ? state.hands[me] : const <Card>[];
    final isStolen = state.stealerIndex != null;
    return PlayerViewDto(
      id: viewer,
      hand: hand,
      opponents: [
        for (var offset = 1; offset < _config.playerCount; offset++)
          _opponent(state, (me + offset) % _config.playerCount, offset),
      ],
      isMyTurnToAct: me == state.actingIndex,
      phase: _phase(state, me, hand),
      isDoublesHand: state.isDoublesHand,
      isCutCardDoubles: state.isCutCardDoubles,
      isLeaster: state.isLeaster,
      queuedDoublesHands: state.pendingDoubles - (state.isDoublesHand ? 1 : 0),
      isIDealer: me == state.dealerIndex,
      isIPicker: me == state.pickerIndex,
      isIGoingAlone: me == state.pickerIndex && state.isPickerGoingAlone,
      // A partner always knows it: they are holding the partner card.
      isIPartner: !isStolen && me == state.partnerIndex,
      isIStealer: me == state.stealerIndex,
      isIRobbed: isStolen && me == state.pickerIndex,
    );
  }

  SeatedPlayer _opponent(MasterGameState state, int seat, int offset) {
    final isStolen = state.stealerIndex != null;
    return SeatedPlayer(
      id: PlayerId(seat),
      seat: switch (offset) {
        1 => RelativeSeat.left,
        2 => RelativeSeat.across,
        _ => RelativeSeat.right,
      },
      isPassed: state.passedIndices.contains(seat),
      isDealer: seat == state.dealerIndex,
      isPicker: seat == state.pickerIndex,
      isGoingAlone: seat == state.pickerIndex && state.isPickerGoingAlone,
      isPartnerCardBuried:
          seat == state.pickerIndex && state.isPartnerCardBuried,
      isDeclinedSteal: state.stealDeclinedIndices.contains(seat),
      isStealer: seat == state.stealerIndex,
      isRobbed: isStolen && seat == state.pickerIndex,
      isPartner:
          !isStolen && seat == state.partnerIndex && _isPartnerPublic(state),
      cardPlayed: _cardOnTable(state, seat),
      isToAct: seat == state.actingIndex,
    );
  }

  /// Who the partner is stays hidden until the partner card is played, or
  /// the hand is over.
  bool _isPartnerPublic(MasterGameState state) {
    return state.isPartnerRevealed ||
        state.phase == InternalPhase.handResult ||
        state.phase == InternalPhase.leasterResult ||
        state.phase == InternalPhase.gameResult;
  }

  Card? _cardOnTable(MasterGameState state, int seat) {
    for (final play in state.currentTrick) {
      if (play.playerIndex == seat) return play.card;
    }
    return null;
  }

  PhaseViewDto _phase(MasterGameState state, int me, List<Card> hand) {
    return switch (state.phase) {
      InternalPhase.notDealt || InternalPhase.pick => const PickPhaseViewDto(),
      InternalPhase.allPass => AllPassPhaseViewDto(
        isRedealDoubles: _config.allPass == AllPassRule.doubles,
      ),
      InternalPhase.bury => _buryPhase(state, me, hand),
      InternalPhase.steal => const StealPhaseViewDto(),
      InternalPhase.trickPlay => TrickPlayPhaseViewDto(
        leadSuit: _failSuitLed(state.currentTrick),
        trick: _plays(state.currentTrick),
        legalCards: _playRules.legalCards(hand, state.currentTrick),
        history: [
          for (final trick in state.completedTricks)
            TakenTrickDto(
              plays: _plays(trick.plays),
              winnerId: PlayerId(trick.winnerIndex),
              points: trick.points,
            ),
        ],
      ),
      InternalPhase.trickResult => TrickResultPhaseViewDto(
        cardPlayed: _cardOnTable(state, me)!,
        trickWinnerId: PlayerId(state.completedTricks.last.winnerIndex),
      ),
      InternalPhase.handResult => HandResultPhaseViewDto(
        results: _scores(state),
        pickingSideCardPoints: state.pickingSideCardPoints,
        isNoTrickPenalty: state.isNoTrickPenalty,
        isTiedHand: state.isTiedHand,
      ),
      InternalPhase.leasterResult => LeasterResultPhaseViewDto(
        results: _scores(state),
        blind: state.blind,
        winnerId: switch (state.leasterWinnerIndex) {
          final int seat => PlayerId(seat),
          null => null,
        },
      ),
      InternalPhase.gameResult => GameResultPhaseViewDto(
        standings: _scores(state),
        endedOnPassedOutHand: state.isEndedOnPassedOutHand,
      ),
    };
  }

  PhaseViewDto _buryPhase(MasterGameState state, int me, List<Card> hand) {
    final isHoldingPartnerCard = hand.contains(_config.partnerCard);
    final isPicker = me == state.pickerIndex;
    return BuryPhaseViewDto(
      isChopAllowed: isPicker && !isHoldingPartnerCard,
      announcedBuryCards: isPicker && isHoldingPartnerCard
          ? [_config.partnerCard]
          : const [],
    );
  }

  Suit? _failSuitLed(List<TrickPlay> trick) {
    if (trick.isEmpty) return null;
    final lead = trick.first.card;
    return _trump.isTrump(lead) ? null : lead.suit;
  }

  List<PlayedCardDto> _plays(List<TrickPlay> plays) => [
    for (final play in plays)
      PlayedCardDto(playerId: PlayerId(play.playerIndex), card: play.card),
  ];

  List<PlayerScore> _scores(MasterGameState state) => [
    for (var seat = 0; seat < _config.playerCount; seat++)
      PlayerScore(
        id: PlayerId(seat),
        handPoints: state.handPoints.isEmpty ? 0 : state.handPoints[seat],
        runningTotal: state.totals[seat],
      ),
  ];
}
