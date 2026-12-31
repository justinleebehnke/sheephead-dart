import 'dart:math';

import 'ai/principles/partner_reader.interface.dart';
import 'card.dart';
import 'card_play_rules.interface.dart';
import 'game_config.dart';
import 'master_game_state.dart';
import 'hand_sorter.interface.dart';
import 'partner_estimate.dto.dart';
import 'phase_view.dto.dart';
import 'played_card.dto.dart';
import 'player_id.dart';
import 'player_score.dart';
import 'player_view.dto.dart';
import 'relative_seat.dart';
import 'revealed_cards.dto.dart';
import 'seat_order.interface.dart';
import 'seated_player.dart';
import 'taken_trick.dto.dart';
import 'trick_play.dart';
import 'trump_evaluator.interface.dart';
import 'view_projector.interface.dart';

class ViewProjector implements IViewProjector {
  const ViewProjector(
    this._config,
    this._playRules,
    this._trump,
    this._partners,
    this._sorter,
    this._order,
  );

  final GameConfig _config;
  final ICardPlayRules _playRules;
  final ITrumpEvaluator _trump;
  final IPartnerReader _partners;
  final IHandSorter _sorter;
  final ISeatOrder _order;

  @override
  PlayerViewDto project(MasterGameState state, PlayerId viewer) {
    // A sitting dealer watches the hand face up, from the chair on their
    // left, and never acts.
    if (_order.isSittingOut(viewer.value, dealer: state.dealerIndex)) {
      return _faceUp(
        _view(
          state,
          PlayerId(_order.next(viewer.value, dealer: state.dealerIndex)),
          const [],
        ),
        state,
        canAct: false,
        isSittingOut: true,
      );
    }
    final view = _view(state, viewer, const []);
    // A face-up table hides nothing, so there is no partner to guess.
    if (_config.isFaceUp) return _faceUp(view, state, canAct: true);
    if (!_config.isPartnerOddsShown) return view;
    // Once the viewer knows the partner, there is nothing left to guess.
    if (view.isIPartner || view.opponents.any((o) => o.isPartner)) return view;
    // Estimated from the finished view alone, so it can't use anything the
    // viewer isn't allowed to see.
    final estimates = _partners.estimate(view);
    return estimates.isEmpty ? view : _view(state, viewer, estimates);
  }

  @override
  PlayerViewDto spectate(MasterGameState state) {
    // From seat 0's chair, or the next one if seat 0 deals and sits out.
    final chair = _order.isSittingOut(0, dealer: state.dealerIndex)
        ? _order.next(0, dealer: state.dealerIndex)
        : 0;
    return _faceUp(
      _view(state, PlayerId(chair), const []),
      state,
      canAct: false,
    );
  }

  /// [view] with every hand, the blind and the bury face up.
  PlayerViewDto _faceUp(
    PlayerViewDto view,
    MasterGameState state, {
    required bool canAct,
    bool isSittingOut = false,
  }) => PlayerViewDto(
    id: view.id,
    hand: view.hand,
    opponents: view.opponents,
    isMyTurnToAct: canAct && view.isMyTurnToAct,
    phase: view.phase,
    isDoublesHand: view.isDoublesHand,
    isCutCardDoubles: view.isCutCardDoubles,
    queuedDoublesHands: view.queuedDoublesHands,
    isLeaster: view.isLeaster,
    isIDealer: view.isIDealer,
    isIPicker: view.isIPicker,
    isIGoingAlone: view.isIGoingAlone,
    isIPartnerCardBuried: view.isIPartnerCardBuried,
    isIPartner: view.isIPartner,
    isIStealer: view.isIStealer,
    isIRobbed: view.isIRobbed,
    standings: view.standings,
    handsRemaining: view.handsRemaining,
    sittingOutId: view.sittingOutId,
    isISittingOut: isSittingOut,
    isCountingAidAllowed: view.isCountingAidAllowed,
    myBury: view.myBury,
    dealNumber: view.dealNumber,
    passOuts: view.passOuts,
    passedHands: view.passedHands,
    revealed: RevealedCardsDto(
      hands: [
        for (var i = 0; i < state.hands.length; i++)
          RevealedHandDto(
            playerId: PlayerId(i),
            cards: _sorter.sort(state.hands[i]),
          ),
      ],
      blind: state.pickerIndex == null ? state.blind : const [],
      buried: state.buriedCards,
      actingId: switch (state.actingIndex) {
        final int seat => PlayerId(seat),
        null => null,
      },
    ),
  );

  PlayerViewDto _view(
    MasterGameState state,
    PlayerId viewer,
    List<PartnerEstimateDto> estimates,
  ) {
    final me = viewer.value;
    final hand = me < state.hands.length
        ? _sorter.sort(state.hands[me])
        : const <Card>[];
    final isStolen = state.stealerIndex != null;
    return PlayerViewDto(
      id: viewer,
      hand: hand,
      opponents: [
        for (final (index, seat) in _othersInHand(state, me).indexed)
          _opponent(state, seat, index + 1),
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
      isIPartnerCardBuried:
          me == state.pickerIndex && state.isPartnerCardBuried,
      // A partner always knows it: they are holding the partner card.
      isIPartner: !isStolen && me == state.partnerIndex,
      isIStealer: me == state.stealerIndex,
      isIRobbed: isStolen && me == state.pickerIndex,
      partnerEstimates: estimates,
      standings: state.totals.isEmpty ? const [] : _scores(state),
      handsRemaining: _handsRemaining(state),
      isCountingAidAllowed: _config.isCountingAidAllowed,
      myBury: me == state.pickerIndex ? state.buriedCards : const [],
      dealNumber: state.dealNumber,
      passOuts: state.passOuts,
      passedHands: state.passedHands,
      sittingOutId: _config.seatCount > _config.playerCount
          ? PlayerId(state.dealerIndex)
          : null,
    );
  }

  /// The other players in this hand, in turn order from [me]'s left.
  List<int> _othersInHand(MasterGameState state, int me) {
    final others = <int>[];
    var seat = me;
    for (var i = 1; i < _config.playerCount; i++) {
      seat = _order.next(seat, dealer: state.dealerIndex);
      others.add(seat);
    }
    return others;
  }

  int _handsRemaining(MasterGameState state) {
    final scheduled = _config.handsPerGame - state.handsPlayed;
    return switch (_config.gameEnd) {
      GameEndRule.endOnSchedule => scheduled,
      GameEndRule.playOutDoubles => max(scheduled, state.pendingDoubles),
    };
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
      isHoldingPartnerCard:
          !isStolen &&
          seat == state.pickerIndex &&
          _isHeldByPickerPublic(state),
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

  /// The picker held the partner card, and the table now knows: they have
  /// played it, or the hand is over.
  bool _isHeldByPickerPublic(MasterGameState state) {
    final picker = state.pickerIndex;
    if (picker == null ||
        state.partnerIndex != null ||
        state.isPickerGoingAlone) {
      return false;
    }
    final played = [
      for (final trick in state.completedTricks) ...trick.plays,
      ...state.currentTrick,
    ];
    return played.any(
          (p) => p.playerIndex == picker && p.card == _config.partnerCard,
        ) ||
        _isPartnerPublic(state);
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
        layingDownId: switch (state.layingDownIndex) {
          final int seat => PlayerId(seat),
          null => null,
        },
      ),
      InternalPhase.handResult => HandResultPhaseViewDto(
        results: _scores(state),
        pickingSideCardPoints: state.pickingSideCardPoints,
        pickingSideTricks: state.pickingSideTricks,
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
        standings: state.totals.isEmpty ? const [] : _scores(state),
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
    for (var seat = 0; seat < _config.seatCount; seat++)
      PlayerScore(
        id: PlayerId(seat),
        handPoints: state.handPoints.isEmpty ? 0 : state.handPoints[seat],
        runningTotal: state.totals[seat],
      ),
  ];
}
