import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/master_game_state.dart';
import 'package:sheephead_engine/src/view_projector.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

/// Every card a view exposes anywhere, so a leak has nowhere to hide.
List<Card> everyCardIn(PlayerViewDto view) {
  final phase = view.phase;
  return [
    ...view.hand,
    for (final opponent in view.opponents) ?opponent.cardPlayed,
    if (phase is BuryPhaseViewDto) ...phase.announcedBuryCards,
    if (phase is TrickResultPhaseViewDto) phase.cardPlayed,
    if (phase is TrickPlayPhaseViewDto) ...[
      ...phase.legalCards,
      for (final play in phase.trick) play.card,
      for (final trick in phase.history)
        for (final play in trick.plays) play.card,
    ],
  ];
}

void main() {
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  final projector = ViewProjector(
    GameConfig.spitzer4(),
    const FollowSuitRules(trump),
    trump,
  );

  final hands = [
    cards('9C KC'),
    cards('QC 7D'),
    cards('JD QD'),
    cards('JS JH'),
  ];

  PlayerViewDto viewOf(MasterGameState state, int seat) =>
      projector.project(state, PlayerId(seat));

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

    test('the settlement carries hand points and running totals by seat', () {
      final state = MasterGameState(
        phase: InternalPhase.handResult,
        hands: hands,
        handPoints: const [-1, 3, -1, -1],
        totals: const [4, 2, -3, -3],
        pickingSideCardPoints: 77,
        isNoTrickPenalty: true,
      );

      final phase = viewOf(state, 0).phase as HandResultPhaseViewDto;
      expect(phase.results.map((r) => r.id.value), [0, 1, 2, 3]);
      expect(phase.results.map((r) => r.handPoints), [-1, 3, -1, -1]);
      expect(phase.results.map((r) => r.runningTotal), [4, 2, -3, -3]);
      expect(phase.pickingSideCardPoints, 77);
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
