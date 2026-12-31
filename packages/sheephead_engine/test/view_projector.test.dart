import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/view_projector.dart';
import 'package:sheephead_engine/src/seat_order.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

/// Every card a view exposes anywhere, so a leak has nowhere to hide.
List<Card> everyCardIn(PlayerViewDto view) {
  final phase = view.phase;
  return [
    ...view.hand,
    for (final passed in view.passedHands) ...passed.cards,
    for (final opponent in view.opponents) ?opponent.cardPlayed,
    if (phase is BuryPhaseViewDto) ...phase.announcedBuryCards,
    if (phase is TrickResultPhaseViewDto) phase.cardPlayed,
    if (view.revealed case final revealed?) ...[
      for (final hand in revealed.hands) ...hand.cards,
      ...revealed.blind,
      ...revealed.buried,
    ],
    if (phase is TrickPlayPhaseViewDto) ...[
      ...phase.legalCards,
      for (final play in phase.trick) play.card,
      for (final trick in phase.history)
        for (final play in trick.plays) play.card,
    ],
  ];
}

/// Estimates every player at 50%, and remembers the views it was shown.
class _FakePartners implements IPartnerReader {
  final seen = <PlayerViewDto>[];

  @override
  List<PartnerEstimateDto> estimate(PlayerViewDto view) {
    seen.add(view);
    return [
      for (final o in view.opponents)
        PartnerEstimateDto(playerId: o.id, percent: 50, evidence: const []),
    ];
  }
}

void main() {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  final projector = ViewProjector(
    GameConfig.spitzer4(),
    const FollowSuitRules(trump),
    trump,
    _FakePartners(),
    const HandSorter(trump),
    SeatOrder(GameConfig.spitzer4()),
  );

  final hands = [
    cards('9C KC'),
    cards('QC 7D'),
    cards('JD QD'),
    cards('JS JH'),
  ];

  PlayerViewDto viewOf(MasterGameState state, int seat) =>
      projector.project(state, PlayerId(seat));

  test('shows the hand in display order', () {
    // Given
    final state = MasterGameState(
      phase: InternalPhase.trickPlay,
      hands: [cards('9C AS KC QS'), ...hands.skip(1)],
      pickerIndex: 1,
      totals: const [0, 0, 0, 0],
    );

    // When
    final view = viewOf(state, 0);

    // Then
    expect(view.hand, cards('QS KC 9C AS'));
  });

  group('game progress', () {
    MasterGameState midGame({int handsPlayed = 0, int pendingDoubles = 0}) =>
        MasterGameState(
          phase: InternalPhase.trickPlay,
          hands: hands,
          pickerIndex: 1,
          totals: const [5, -3, 2, -4],
          handsPlayed: handsPlayed,
          pendingDoubles: pendingDoubles,
          isDoublesHand: pendingDoubles > 0,
        );

    test('every view carries each player\'s running total', () {
      // When
      final view = viewOf(midGame(), 2);

      // Then
      expect(
        {for (final s in view.standings) s.id.value: s.runningTotal},
        {0: 5, 1: -3, 2: 2, 3: -4},
      );
    });

    test('counts the hands left in the game, this one included', () {
      // When: 3 of the game's 16 hands (4 rounds of 4) are done.
      final view = viewOf(midGame(handsPlayed: 3), 0);

      // Then
      expect(view.handsRemaining, 13);
    });

    test('when doubles are played out, queued doubles can extend the game', () {
      // Given
      final playOut = ViewProjector(
        GameConfig.spitzer4(gameEnd: GameEndRule.playOutDoubles),
        const FollowSuitRules(trump),
        trump,
        _FakePartners(),
        const HandSorter(trump),
        SeatOrder(GameConfig.spitzer4()),
      );

      // When: one scheduled hand left, but four doubles hands queued.
      final view = playOut.project(
        midGame(handsPlayed: 15, pendingDoubles: 4),
        const PlayerId(0),
      );

      // Then
      expect(view.handsRemaining, 4);
    });
  });

  group('partner odds', () {
    final state = MasterGameState(
      phase: InternalPhase.trickPlay,
      hands: hands,
      blind: cards('9D 8D'),
      buriedCards: cards('AC AS'),
      pickerIndex: 1,
      partnerIndex: 2,
      totals: const [0, 0, 0, 0],
    );

    test('are left out unless the table shows them', () {
      // When
      final view = viewOf(state, 0);

      // Then
      expect(view.partnerEstimates, isEmpty);
    });

    test('are estimated from the viewer\'s own view when shown', () {
      // Given
      final partners = _FakePartners();
      final shown = ViewProjector(
        GameConfig.spitzer4(isPartnerOddsShown: true),
        const FollowSuitRules(trump),
        trump,
        partners,
        const HandSorter(trump),
        SeatOrder(GameConfig.spitzer4()),
      );

      // When
      final view = shown.project(state, const PlayerId(0));

      // Then
      expect(view.partnerEstimates.map((e) => e.percent), [50, 50, 50]);
      expect(partners.seen.single.hand, cards('KC 9C'));
      expect(partners.seen.single.partnerEstimates, isEmpty);
    });

    group('are dropped once the viewer knows the partner', () {
      final shown = ViewProjector(
        GameConfig.spitzer4(isPartnerOddsShown: true),
        const FollowSuitRules(trump),
        trump,
        _FakePartners(),
        const HandSorter(trump),
        SeatOrder(GameConfig.spitzer4()),
      );

      test('because the J♦ has been played', () {
        // When
        final revealed = MasterGameState(
          phase: InternalPhase.trickPlay,
          hands: hands,
          pickerIndex: 1,
          partnerIndex: 2,
          isPartnerRevealed: true,
          totals: const [0, 0, 0, 0],
        );
        final view = shown.project(revealed, const PlayerId(0));

        // Then
        expect(view.partnerEstimates, isEmpty);
      });

      test('because the viewer holds the J♦', () {
        // When: seat 2 is the partner.
        final view = shown.project(state, const PlayerId(2));

        // Then
        expect(view.partnerEstimates, isEmpty);
      });
    });
  });

  group('hidden information', () {
    for (final phase in [
      InternalPhase.pick,
      InternalPhase.bury,
      InternalPhase.steal,
      InternalPhase.trickPlay,
    ]) {
      test('in ${phase.name}, a view holds no card from another hand, the '
          'blind or the bury', () {
        final state = MasterGameState(
          phase: phase,
          hands: hands,
          blind: cards('9D 8D'),
          buriedCards: cards('AC AS'),
          pickerIndex: 1,
          partnerIndex: 2,
          totals: const [0, 0, 0, 0],
        );

        for (var seat = 0; seat < 4; seat++) {
          expect(
            everyCardIn(viewOf(state, seat)).toSet(),
            hands[seat].toSet(),
            reason: 'seat $seat',
          );
        }
      });
    }

    test('cards on the table are public; the hands behind them are not', () {
      final state = MasterGameState(
        phase: InternalPhase.trickPlay,
        hands: hands,
        currentTrick: [TrickPlay(playerIndex: 3, card: card('AH'))],
        totals: const [0, 0, 0, 0],
      );

      expect(everyCardIn(viewOf(state, 0)).toSet(), {...cards('9C KC AH')});
    });

    test('the picker is not told who holds the partner card', () {
      final state = MasterGameState(
        phase: InternalPhase.trickPlay,
        hands: hands,
        pickerIndex: 1,
        partnerIndex: 2,
        totals: const [0, 0, 0, 0],
      );

      expect(viewOf(state, 1).opponents.any((o) => o.isPartner), isFalse);
      expect(viewOf(state, 2).isIPartner, isTrue);
    });

    test('a revealed partner is shown to everyone', () {
      final state = MasterGameState(
        phase: InternalPhase.trickPlay,
        hands: hands,
        pickerIndex: 1,
        partnerIndex: 2,
        isPartnerRevealed: true,
        totals: const [0, 0, 0, 0],
      );

      for (final seat in [0, 1, 3]) {
        final partner = viewOf(
          state,
          seat,
        ).opponents.firstWhere((o) => o.id.value == 2);
        expect(partner.isPartner, isTrue);
      }
    });

    test('once the blind is stolen nobody is shown as a partner', () {
      final state = MasterGameState(
        phase: InternalPhase.handResult,
        hands: hands,
        pickerIndex: 1,
        partnerIndex: 2,
        stealerIndex: 3,
        isPartnerRevealed: true,
        handPoints: const [0, 0, 0, 0],
        totals: const [0, 0, 0, 0],
      );

      expect(viewOf(state, 0).opponents.any((o) => o.isPartner), isFalse);
      expect(viewOf(state, 2).isIPartner, isFalse);
    });
  });

  group('counting aids', () {
    ViewProjector projectorFor(GameConfig config) => ViewProjector(
      config,
      const FollowSuitRules(trump),
      trump,
      _FakePartners(),
      const HandSorter(trump),
      SeatOrder(config),
    );
    final state = MasterGameState(
      phase: InternalPhase.trickPlay,
      hands: hands,
      totals: const [0, 0, 0, 0],
    );

    test('a view says when the table allows counting aids', () {
      final view = projectorFor(
        GameConfig.spitzer4(),
      ).project(state, PlayerId(0));
      expect(view.isCountingAidAllowed, isTrue);
    });

    test('a table can forbid them', () {
      final view = projectorFor(
        GameConfig.spitzer4(isCountingAidAllowed: false),
      ).project(state, PlayerId(0));
      expect(view.isCountingAidAllowed, isFalse);
    });
  });

  group('a spectator', () {
    final state = MasterGameState(
      phase: InternalPhase.trickPlay,
      hands: hands,
      blind: cards('9D 8D'),
      buriedCards: cards('AC AS'),
      pickerIndex: 1,
      partnerIndex: 2,
      actingIndex: 0,
      totals: const [0, 0, 0, 0],
    );

    test('sees every hand, by seat', () {
      // When
      final view = projector.spectate(state);

      // Then
      expect(view.revealed!.hands.map((h) => h.playerId.value), [0, 1, 2, 3]);
      expect(view.revealed!.hands[2].cards.toSet(), hands[2].toSet());
    });

    test('sees the blind before anyone picks it up', () {
      // Given
      final beforePick = MasterGameState(
        phase: InternalPhase.pick,
        hands: hands,
        blind: cards('9D 8D'),
        actingIndex: 1,
        totals: const [0, 0, 0, 0],
      );

      // When
      final view = projector.spectate(beforePick);

      // Then
      expect(view.revealed!.blind, cards('9D 8D'));
    });

    test('sees the bury, and no blind once it is picked up', () {
      // When
      final view = projector.spectate(state);

      // Then
      expect(view.revealed!.buried, cards('AC AS'));
      expect(view.revealed!.blind, isEmpty);
    });

    test('is never asked to act, but is shown whose turn it is', () {
      // When
      final view = projector.spectate(state);

      // Then
      expect(view.isMyTurnToAct, isFalse);
      expect(view.revealed!.actingId, PlayerId(0));
    });

    test('players are shown nothing revealed', () {
      // When
      final view = viewOf(state, 3);

      // Then
      expect(view.revealed, isNull);
    });
  });

  group('a face-up table', () {
    final faceUp = ViewProjector(
      GameConfig.spitzer4(isFaceUp: true, isPartnerOddsShown: true),
      const FollowSuitRules(trump),
      trump,
      _FakePartners(),
      const HandSorter(trump),
      SeatOrder(GameConfig.spitzer4()),
    );
    final state = MasterGameState(
      phase: InternalPhase.trickPlay,
      hands: hands,
      blind: cards('9D 8D'),
      buriedCards: cards('AC AS'),
      pickerIndex: 1,
      partnerIndex: 2,
      actingIndex: 3,
      totals: const [0, 0, 0, 0],
    );

    test('shows every player every hand and the bury', () {
      // When
      final view = faceUp.project(state, PlayerId(3));

      // Then
      expect(view.revealed!.hands[0].cards.toSet(), hands[0].toSet());
      expect(view.revealed!.buried, cards('AC AS'));
    });

    test('a player still acts on their turn', () {
      // When
      final view = faceUp.project(state, PlayerId(3));

      // Then
      expect(view.isMyTurnToAct, isTrue);
    });

    test('has no partner odds: there is nothing left to guess', () {
      // When
      final view = faceUp.project(state, PlayerId(3));

      // Then
      expect(view.partnerEstimates, isEmpty);
    });
  });

  group('whose turn', () {
    test('only the acting seat is told to act', () {
      final state = MasterGameState(
        phase: InternalPhase.pick,
        hands: hands,
        actingIndex: 2,
      );

      expect(
        [
          for (var seat = 0; seat < 4; seat++)
            viewOf(state, seat).isMyTurnToAct,
        ],
        [false, false, true, false],
      );
    });

    test('nobody is told to act when the engine is passing through', () {
      final state = MasterGameState(phase: InternalPhase.allPass, hands: hands);

      expect(viewOf(state, 0).isMyTurnToAct, isFalse);
    });
  });

  group('phases', () {
    test('a fail lead names its suit', () {
      final state = MasterGameState(
        phase: InternalPhase.trickPlay,
        hands: hands,
        currentTrick: [TrickPlay(playerIndex: 3, card: card('AH'))],
      );

      final phase = viewOf(state, 0).phase as TrickPlayPhaseViewDto;
      expect(phase.leadSuit, Suit.hearts);
    });

    test('an empty table names no suit', () {
      final state = MasterGameState(
        phase: InternalPhase.trickPlay,
        hands: hands,
      );

      final phase = viewOf(state, 0).phase as TrickPlayPhaseViewDto;
      expect(phase.leadSuit, isNull);
    });

    group('a trick result', () {
      MasterGameState trickTaken({int? layingDown}) => MasterGameState(
        phase: InternalPhase.trickResult,
        hands: hands,
        pickerIndex: 1,
        totals: const [0, 0, 0, 0],
        currentTrick: [
          for (var seat = 0; seat < 4; seat++)
            TrickPlay(playerIndex: seat, card: cards('AH 10H KH 9H')[seat]),
        ],
        completedTricks: const [
          CompletedTrick(plays: [], winnerIndex: 0, points: 0),
        ],
        layingDownIndex: layingDown,
      );

      test('names who laid down', () {
        // When
        final view = viewOf(trickTaken(layingDown: 2), 3);

        // Then
        final phase = view.phase as TrickResultPhaseViewDto;
        expect(phase.layingDownId, PlayerId(2));
      });

      test('names nobody while every trick is still played by hand', () {
        // When
        final view = viewOf(trickTaken(), 3);

        // Then
        final phase = view.phase as TrickResultPhaseViewDto;
        expect(phase.layingDownId, isNull);
      });
    });

    test('the settlement carries hand points and running totals by seat', () {
      final state = MasterGameState(
        phase: InternalPhase.handResult,
        hands: hands,
        handPoints: const [-1, 3, -1, -1],
        totals: const [4, 2, -3, -3],
        pickingSideCardPoints: 77,
        pickingSideTricks: TricksTaken.none,
        isNoTrickPenalty: true,
      );

      final phase = viewOf(state, 0).phase as HandResultPhaseViewDto;
      expect(phase.results.map((r) => r.id.value), [0, 1, 2, 3]);
      expect(phase.results.map((r) => r.handPoints), [-1, 3, -1, -1]);
      expect(phase.results.map((r) => r.runningTotal), [4, 2, -3, -3]);
      expect(phase.pickingSideCardPoints, 77);
      expect(phase.pickingSideTricks, TricksTaken.none);
      expect(phase.isNoTrickPenalty, isTrue);
    });

    test('final standings after a passed-out game have no hand points', () {
      final state = MasterGameState(
        phase: InternalPhase.gameResult,
        hands: hands,
        totals: const [4, 2, -3, -3],
        isEndedOnPassedOutHand: true,
      );

      final phase = viewOf(state, 0).phase as GameResultPhaseViewDto;
      expect(phase.standings.map((r) => r.handPoints), [0, 0, 0, 0]);
      expect(phase.standings.map((r) => r.runningTotal), [4, 2, -3, -3]);
      expect(phase.endedOnPassedOutHand, isTrue);
    });
  });
}
