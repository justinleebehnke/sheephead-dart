import 'card.dart';
import 'event.dart';
import 'event_reducer.interface.dart';
import 'game_config.dart';
import 'hand_scorer.interface.dart';
import 'leaster_scorer.interface.dart';
import 'master_game_state.dart';
import 'passed_hand.dto.dart';
import 'player_id.dart';
import 'seat_order.interface.dart';
import 'trick_play.dart';
import 'trick_resolver.interface.dart';
import 'tricks_taken.dart';
import 'trump_evaluator.interface.dart';

class EventReducer implements IEventReducer {
  const EventReducer(
    this._config,
    this._resolver,
    this._trump,
    this._scorer,
    this._leasterScorer,
    this._order,
  );

  final GameConfig _config;
  final ITrickResolver _resolver;
  final ITrumpEvaluator _trump;
  final IHandScorer _scorer;
  final ILeasterScorer _leasterScorer;
  final ISeatOrder _order;

  @override
  MasterGameState apply(MasterGameState state, Event event) {
    return switch (event) {
      HandDealtEvent e => _dealt(state, e),
      PlayerPassedEvent e => _passed(state, e),
      PlayerPickedEvent e => _picked(state, e),
      CardsBuriedEvent e => _buried(state, e),
      StealDeclinedEvent e => _stealDeclined(state, e),
      BlindStolenEvent e => _copy(
        state,
        phase: InternalPhase.trickPlay,
        actingIndex: _leftOf(state, state.dealerIndex),
        stealerIndex: e.playerIndex,
      ),
      CardPlayedEvent e => _played(state, e),
      TrickCollectedEvent() => _collected(state),
      TrickAutoPlayedEvent e => _autoPlayed(state, e),
      GameEndedEvent() => _copy(
        state,
        phase: InternalPhase.gameResult,
        clearActing: true,
      ),
    };
  }

  /// A round is one deal by every seat.
  int get _roundOfDoubles => _config.seatCount;

  /// The next player in the hand, passing over a sitting dealer.
  int _leftOf(MasterGameState state, int seat) =>
      _order.next(seat, dealer: state.dealerIndex);

  /// A fresh hand: everything about the previous hand is dropped; only the
  /// session-long tallies carry over.
  MasterGameState _dealt(MasterGameState state, HandDealtEvent event) {
    final cutCard = _config.roundOfDoublesCutCard;
    // The cut card is the last card dealt: the dealer's, or the last
    // player's when the dealer sits.
    final lastDealt = event.hands[_order.last(dealer: event.dealerIndex)];
    final isCutCardDoubles = cutCard != null && lastDealt.last == cutCard;
    final pendingDoubles =
        state.pendingDoubles + (isCutCardDoubles ? _roundOfDoubles : 0);
    return MasterGameState(
      phase: InternalPhase.pick,
      hands: event.hands,
      blind: event.blind,
      dealerIndex: event.dealerIndex,
      actingIndex: _order.next(event.dealerIndex, dealer: event.dealerIndex),
      totals: state.totals.isEmpty
          ? List.filled(_config.seatCount, 0)
          : state.totals,
      handsPlayed: state.handsPlayed,
      pendingDoubles: pendingDoubles,
      isDoublesHand: pendingDoubles > 0,
      isCutCardDoubles: isCutCardDoubles,
      dealNumber: state.dealNumber + 1,
      passOuts: state.passOuts,
      passedHands: state.passedHands,
    );
  }

  MasterGameState _passed(MasterGameState state, PlayerPassedEvent event) {
    final passed = {...state.passedIndices, event.playerIndex};
    if (passed.length < _config.playerCount) {
      return _copy(
        state,
        passedIndices: passed,
        actingIndex: _leftOf(state, event.playerIndex),
      );
    }
    if (_config.allPass == AllPassRule.leaster) {
      return _copy(
        state,
        phase: InternalPhase.trickPlay,
        passedIndices: passed,
        passOuts: state.passOuts + 1,
        actingIndex: _leftOf(state, state.dealerIndex),
        isLeaster: true,
      );
    }
    if (_config.allPass == AllPassRule.redeal) {
      return _copy(
        state,
        phase: InternalPhase.allPass,
        passedIndices: passed,
        passOuts: state.passOuts + 1,
        clearActing: true,
      );
    }
    final handsPerGame = _config.handsPerGame;
    final isFinalHand =
        state.handsPlayed + 1 >= handsPerGame &&
        _config.gameEnd == GameEndRule.endOnSchedule;
    return _copy(
      state,
      phase: isFinalHand ? InternalPhase.gameResult : InternalPhase.allPass,
      passedIndices: passed,
      passOuts: state.passOuts + 1,
      clearActing: true,
      pendingDoubles: state.pendingDoubles + 1,
      isEndedOnPassedOutHand: isFinalHand,
    );
  }

  MasterGameState _picked(MasterGameState state, PlayerPickedEvent event) {
    return _copy(
      state,
      phase: InternalPhase.bury,
      actingIndex: event.playerIndex,
      pickerIndex: event.playerIndex,
      hands: _withHand(state, event.playerIndex, [
        ...state.hands[event.playerIndex],
        ...state.blind,
      ]),
    );
  }

  MasterGameState _buried(MasterGameState state, CardsBuriedEvent event) {
    final hands = _withHand(state, event.playerIndex, [
      for (final card in state.hands[event.playerIndex])
        if (!event.cards.contains(card)) card,
    ]);

    int? partnerIndex;
    if (!event.isGoingAlone) {
      for (var seat = 0; seat < _config.seatCount; seat++) {
        if (seat != event.playerIndex &&
            hands[seat].contains(_config.partnerCard)) {
          partnerIndex = seat;
        }
      }
    }

    // Going alone openly (a chop, or burying the partner card announced)
    // blocks the steal. A picker who secretly holds the partner card is not
    // going alone openly, so the steal is offered: skipping it would tell
    // the table the picker holds it.
    final isStealOffered =
        _config.isStealTheBlindEnabled &&
        !event.isGoingAlone &&
        event.playerIndex != _order.last(dealer: state.dealerIndex);

    return _copy(
      state,
      phase: isStealOffered ? InternalPhase.steal : InternalPhase.trickPlay,
      actingIndex: _leftOf(
        state,
        isStealOffered ? event.playerIndex : state.dealerIndex,
      ),
      hands: hands,
      buriedCards: List.unmodifiable(event.cards),
      isPickerGoingAlone: event.isGoingAlone,
      isPartnerCardBuried: event.isPartnerCardBuried,
      partnerIndex: partnerIndex,
    );
  }

  MasterGameState _stealDeclined(
    MasterGameState state,
    StealDeclinedEvent event,
  ) {
    final isLastOffer =
        event.playerIndex == _order.last(dealer: state.dealerIndex);
    return _copy(
      state,
      phase: isLastOffer ? InternalPhase.trickPlay : InternalPhase.steal,
      actingIndex: _leftOf(
        state,
        isLastOffer ? state.dealerIndex : event.playerIndex,
      ),
      stealDeclinedIndices: {...state.stealDeclinedIndices, event.playerIndex},
    );
  }

  MasterGameState _played(MasterGameState state, CardPlayedEvent event) {
    final hands = _withHand(state, event.playerIndex, [
      for (final card in state.hands[event.playerIndex])
        if (card != event.card) card,
    ]);
    final trick = List<TrickPlay>.unmodifiable([
      ...state.currentTrick,
      TrickPlay(playerIndex: event.playerIndex, card: event.card),
    ]);
    final isPartnerRevealed =
        state.isPartnerRevealed ||
        (event.card == _config.partnerCard &&
            event.playerIndex == state.partnerIndex);

    if (trick.length < _config.playerCount) {
      return _copy(
        state,
        hands: hands,
        currentTrick: trick,
        actingIndex: _leftOf(state, event.playerIndex),
        isPartnerRevealed: isPartnerRevealed,
      );
    }

    var points = 0;
    for (final play in trick) {
      points += _trump.cardPoints(play.card);
    }
    return _copy(
      state,
      phase: InternalPhase.trickResult,
      hands: hands,
      currentTrick: trick,
      clearActing: true,
      isPartnerRevealed: isPartnerRevealed,
      completedTricks: List.unmodifiable([
        ...state.completedTricks,
        CompletedTrick(
          plays: trick,
          winnerIndex: _resolver.winner(trick),
          points: points,
        ),
      ]),
    );
  }

  MasterGameState _autoPlayed(
    MasterGameState state,
    TrickAutoPlayedEvent event,
  ) {
    var next = _collected(state);
    for (final play in event.plays) {
      next = _played(
        next,
        CardPlayedEvent(playerIndex: play.playerIndex, card: play.card),
      );
    }
    return _copy(next, layingDownIndex: event.layingDownIndex);
  }

  MasterGameState _collected(MasterGameState state) {
    if (state.completedTricks.length < _config.handSize) {
      return _copy(
        state,
        phase: InternalPhase.trickPlay,
        currentTrick: const [],
        actingIndex: state.completedTricks.last.winnerIndex,
      );
    }
    if (state.isLeaster) return _leasterSettled(state);
    final outcome = _scorer.score(state);
    final isTiedRound = outcome.isTiedHand && _config.isTiedHandRoundOfDoubles;
    return _copy(
      state,
      phase: InternalPhase.handResult,
      currentTrick: const [],
      clearActing: true,
      handPoints: outcome.points,
      pickingSideCardPoints: outcome.pickingSideCardPoints,
      pickingSideTricks: outcome.pickingSideTricks,
      isNoTrickPenalty: outcome.isNoTrickPenalty,
      isTiedHand: outcome.isTiedHand,
      totals: List.unmodifiable([
        for (var seat = 0; seat < _config.seatCount; seat++)
          state.totals[seat] + outcome.points[seat],
      ]),
      handsPlayed: state.handsPlayed + 1,
      passedHands: _withPassedHands(state),
      pendingDoubles:
          state.pendingDoubles -
          (state.isDoublesHand ? 1 : 0) +
          (isTiedRound ? _roundOfDoubles : 0),
    );
  }

  MasterGameState _leasterSettled(MasterGameState state) {
    final outcome = _leasterScorer.score(state);
    return _copy(
      state,
      phase: InternalPhase.leasterResult,
      currentTrick: const [],
      clearActing: true,
      handPoints: outcome.points,
      leasterWinnerIndex: outcome.winnerIndex,
      totals: List.unmodifiable([
        for (var seat = 0; seat < _config.seatCount; seat++)
          state.totals[seat] + outcome.points[seat],
      ]),
      handsPlayed: state.handsPlayed + 1,
      passedHands: _withPassedHands(state),
      pendingDoubles: state.pendingDoubles - (state.isDoublesHand ? 1 : 0),
    );
  }

  /// The hands passed so far, with those of the hand just played out. Those
  /// who passed are noted in pick order.
  List<PassedHandDto> _withPassedHands(MasterGameState state) =>
      List.unmodifiable([
        ...state.passedHands,
        for (final (seat, player) in state.passedIndices.indexed)
          PassedHandDto(
            playerId: PlayerId(player),
            seat: seat,
            cards: List.unmodifiable([
              for (final trick in state.completedTricks)
                for (final play in trick.plays)
                  if (play.playerIndex == player) play.card,
            ]),
          ),
      ]);

  List<List<Card>> _withHand(MasterGameState state, int seat, List<Card> hand) {
    return List.unmodifiable([
      for (var i = 0; i < state.hands.length; i++)
        i == seat ? List<Card>.unmodifiable(hand) : state.hands[i],
    ]);
  }

  MasterGameState _copy(
    MasterGameState state, {
    InternalPhase? phase,
    List<List<Card>>? hands,
    int? actingIndex,
    bool clearActing = false,
    Set<int>? passedIndices,
    int? pickerIndex,
    List<Card>? buriedCards,
    bool? isPickerGoingAlone,
    bool? isPartnerCardBuried,
    int? partnerIndex,
    bool? isPartnerRevealed,
    Set<int>? stealDeclinedIndices,
    int? stealerIndex,
    List<TrickPlay>? currentTrick,
    List<CompletedTrick>? completedTricks,
    List<int>? handPoints,
    int? pickingSideCardPoints,
    TricksTaken? pickingSideTricks,
    bool? isNoTrickPenalty,
    bool? isTiedHand,
    List<int>? totals,
    int? handsPlayed,
    int? pendingDoubles,
    bool? isEndedOnPassedOutHand,
    bool? isLeaster,
    int? leasterWinnerIndex,
    int? layingDownIndex,
    int? passOuts,
    List<PassedHandDto>? passedHands,
  }) {
    return MasterGameState(
      phase: phase ?? state.phase,
      hands: hands ?? state.hands,
      blind: state.blind,
      dealerIndex: state.dealerIndex,
      actingIndex: clearActing ? null : actingIndex ?? state.actingIndex,
      passedIndices: passedIndices ?? state.passedIndices,
      pickerIndex: pickerIndex ?? state.pickerIndex,
      buriedCards: buriedCards ?? state.buriedCards,
      isPickerGoingAlone: isPickerGoingAlone ?? state.isPickerGoingAlone,
      isPartnerCardBuried: isPartnerCardBuried ?? state.isPartnerCardBuried,
      partnerIndex: partnerIndex ?? state.partnerIndex,
      isPartnerRevealed: isPartnerRevealed ?? state.isPartnerRevealed,
      stealDeclinedIndices: stealDeclinedIndices ?? state.stealDeclinedIndices,
      stealerIndex: stealerIndex ?? state.stealerIndex,
      currentTrick: currentTrick ?? state.currentTrick,
      completedTricks: completedTricks ?? state.completedTricks,
      handPoints: handPoints ?? state.handPoints,
      pickingSideCardPoints:
          pickingSideCardPoints ?? state.pickingSideCardPoints,
      pickingSideTricks: pickingSideTricks ?? state.pickingSideTricks,
      isNoTrickPenalty: isNoTrickPenalty ?? state.isNoTrickPenalty,
      isTiedHand: isTiedHand ?? state.isTiedHand,
      totals: totals ?? state.totals,
      handsPlayed: handsPlayed ?? state.handsPlayed,
      pendingDoubles: pendingDoubles ?? state.pendingDoubles,
      isDoublesHand: state.isDoublesHand,
      isCutCardDoubles: state.isCutCardDoubles,
      isEndedOnPassedOutHand:
          isEndedOnPassedOutHand ?? state.isEndedOnPassedOutHand,
      isLeaster: isLeaster ?? state.isLeaster,
      leasterWinnerIndex: leasterWinnerIndex ?? state.leasterWinnerIndex,
      layingDownIndex: layingDownIndex ?? state.layingDownIndex,
      dealNumber: state.dealNumber,
      passOuts: passOuts ?? state.passOuts,
      passedHands: passedHands ?? state.passedHands,
    );
  }
}
