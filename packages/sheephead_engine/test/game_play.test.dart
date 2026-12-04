import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';
import 'support/stacked_shuffler.dart';
import 'support/table.dart';

void main() {
  late Table table;

  setUp(() => table = Table.dealt([strongSeatOneDeal]));

  group('the opening deal', () {
    test('gives every player six cards', () {
      for (var seat = 0; seat < 4; seat++) {
        expect(table.view(seat).hand, hasLength(6));
      }
    });

    test('rests in the pick phase for everyone', () {
      for (var seat = 0; seat < 4; seat++) {
        expect(table.view(seat).phase, isA<PickPhaseViewDto>());
      }
    });

    test('seat 0 deals first', () {
      expect(table.view(0).isIDealer, isTrue);
      expect(table.seen(0, by: 2).isDealer, isTrue);
    });

    test('the player left of the dealer acts first, and only them', () {
      final acting = [
        for (var seat = 0; seat < 4; seat++)
          if (table.view(seat).isMyTurnToAct) seat,
      ];
      expect(acting, [1]);
    });

    test('everyone can see whose turn it is', () {
      final toAct = [
        for (final o in table.view(0).opponents)
          if (o.isToAct) o.id.value,
      ];
      expect(toAct, [1]);
      expect(table.seen(2, by: 3).isToAct, isFalse);
    });

    test('opponents are seated left, across and right in turn order', () {
      final opponents = table.view(1).opponents;
      expect(opponents.map((o) => o.seat), [
        RelativeSeat.left,
        RelativeSeat.across,
        RelativeSeat.right,
      ]);
      expect(opponents.map((o) => o.id.value), [2, 3, 0]);
    });

    test('is not a doubles hand', () {
      expect(table.view(0).isDoublesHand, isFalse);
    });

    test('a seeded shuffle deals the same hands every time', () {
      IGameSession seeded() => const EngineFactory().createSession(
        GameConfig.spitzer4(),
        RandomShuffler(Random(3)),
      );
      expect(
        seeded().viewFor(const PlayerId(2)).hand,
        seeded().viewFor(const PlayerId(2)).hand,
      );
    });

    test('a deck that cannot be dealt evenly is refused', () {
      final config = GameConfig(
        playerCount: 4,
        handSize: 7,
        blindSize: 2,
        roundsPerGame: 1,
        deckComposition: DeckComposition.spitzer(),
      );
      expect(
        () => const EngineFactory().createSession(
          config,
          RandomShuffler(Random(0)),
        ),
        throwsArgumentError,
      );
    });
  });

  group('picking', () {
    test('a pass moves the turn to the left', () {
      table.pass(1);
      expect(table.acting, 2);
    });

    test('a pass is visible to the table', () {
      table.pass(1);
      expect(table.seen(1, by: 0).isPassed, isTrue);
      expect(table.seen(2, by: 0).isPassed, isFalse);
    });

    test('passing out of turn is rejected', () {
      expect(table.pass(0), isA<Rejected>());
    });

    test('picking out of turn is rejected', () {
      expect(table.pick(3), isA<Rejected>());
    });

    test('the picker takes the blind into their hand', () {
      table.pick(1);
      expect(table.view(1).hand, hasLength(8));
      expect(table.view(1).hand, containsAll(cards('9D 8D')));
    });

    test('everyone moves to the bury phase, the picker to act', () {
      table.pick(1);
      expect(table.view(0).phase, isA<BuryPhaseViewDto>());
      expect(table.acting, 1);
      expect(table.view(1).isIPicker, isTrue);
      expect(table.seen(1, by: 3).isPicker, isTrue);
    });

    test('nobody else sees the blind', () {
      table.pick(1);
      for (final seat in [0, 2, 3]) {
        expect(table.view(seat).hand, hasLength(6));
        expect(table.view(seat).hand, isNot(contains(card('9D'))));
      }
    });
  });

  group('burying', () {
    setUp(() => table.pick(1));

    test('returns the picker to six cards', () {
      table.bury(1, cards('AC AS'));
      expect(table.view(1).hand, cards('QC 7D QS QH 9D 8D'));
    });

    test('a picker without the J♦ may chop', () {
      final phase = table.view(1).phase as BuryPhaseViewDto;
      expect(phase.isChopAllowed, isTrue);
      expect(phase.announcedBuryCards, isEmpty);
    });

    test('nobody but the picker is offered the chop', () {
      final phase = table.view(2).phase as BuryPhaseViewDto;
      expect(phase.isChopAllowed, isFalse);
      expect(phase.announcedBuryCards, isEmpty);
    });

    test('a chop is announced to the table', () {
      table.bury(1, cards('AC AS'), chop: true);
      expect(table.seen(1, by: 0).isGoingAlone, isTrue);
      expect(table.seen(1, by: 0).isPartnerCardBuried, isFalse);
      expect(table.view(1).isIGoingAlone, isTrue);
    });

    test('a rejected bury changes nothing', () {
      table.bury(1, cards('AC'));
      expect(table.view(1).hand, hasLength(8));
      expect(table.phase, isA<BuryPhaseViewDto>());
    });
  });

  group('a picker holding the J♦', () {
    // Seat 1 deals after one hand; here we put the J♦ in the blind instead.
    setUp(() {
      table = Table.dealt([
        '9C KC 9S KS 9H KH '
            'QC 7D QS QH AC AS '
            '9D QD JC 10C 10S 10H '
            'JS JH AD 10D KD AH '
            'JD 8D',
      ]);
      table.pick(1);
    });

    test('may not chop, and is told which card needs announcing', () {
      final phase = table.view(1).phase as BuryPhaseViewDto;
      expect(phase.isChopAllowed, isFalse);
      expect(phase.announcedBuryCards, cards('JD'));
    });

    test('has no partner, though the table is not told', () {
      table.bury(1, cards('AC AS'));
      for (var seat = 0; seat < 4; seat++) {
        expect(table.view(seat).isIPartner, isFalse);
      }
      expect(table.seen(1, by: 0).isGoingAlone, isFalse);
    });

    test('cannot block the steal', () {
      table.bury(1, cards('AC AS'));
      expect(table.phase, isA<StealPhaseViewDto>());
    });

    test('is shown to hold it once they play it, not before', () {
      table.bury(1, cards('AC AS'));
      table.declineAllSteals();
      expect(table.seen(1, by: 0).isHoldingPartnerCard, isFalse);

      table.play(1, cards('JD').single);

      expect(table.seen(1, by: 0).isHoldingPartnerCard, isTrue);
      expect(table.seen(1, by: 0).isPartner, isFalse);
    });

    test('goes alone, announced, by burying it', () {
      table.bury(1, cards('JD 8D'), chop: true);
      expect(table.seen(1, by: 0).isGoingAlone, isTrue);
    });

    test('the table is told the J♦ was buried, not that it was a chop', () {
      table.bury(1, cards('JD 8D'), chop: true);
      expect(table.seen(1, by: 0).isPartnerCardBuried, isTrue);
    });

    test('the picker\'s own view knows the J♦ was buried, not chopped', () {
      table.bury(1, cards('JD 8D'), chop: true);
      expect(table.view(1).isIPartnerCardBuried, isTrue);
    });

    test('holding it is not burying it', () {
      table.bury(1, cards('AC AS'));
      expect(table.view(1).isIPartnerCardBuried, isFalse);
    });

    test('burying it announced blocks the steal, like a chop', () {
      table.bury(1, cards('JD 8D'), chop: true);
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
      expect(table.acting, 1);
    });
  });

  group('stealing the blind', () {
    setUp(() {
      table.pick(1);
      table.bury(1, cards('AC AS'));
    });

    test('is offered once the bury is done, first to the picker\'s left', () {
      expect(table.phase, isA<StealPhaseViewDto>());
      expect(table.acting, 2);
    });

    test('a decline passes the offer on and is visible', () {
      table.decline(2);
      expect(table.acting, 3);
      expect(table.seen(2, by: 0).isDeclinedSteal, isTrue);
    });

    test('the offer ends with the dealer', () {
      table.decline(2);
      table.decline(3);
      table.decline(0);
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
    });

    test('the first to accept gets it and nobody else is asked', () {
      table.decline(2);
      table.steal(3);
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
      expect(table.seen(0, by: 1).isDeclinedSteal, isFalse);
    });

    test('the table sees the steal before a card is played', () {
      table.steal(2);
      expect(table.seen(2, by: 0).isStealer, isTrue);
      expect(table.seen(1, by: 0).isRobbed, isTrue);
      expect(table.view(2).isIStealer, isTrue);
      expect(table.view(1).isIRobbed, isTrue);
      final phase = table.phase as TrickPlayPhaseViewDto;
      expect(phase.trick, isEmpty);
    });

    test('the picker sees what they buried; no one else does', () {
      expect(table.view(1).myBury, cards('AC AS'));
      expect(table.view(2).myBury, isEmpty);
    });

    test('a stealer never sees the bury; the robbed picker still knows '
        'what they buried', () {
      table.steal(2);
      expect(table.view(2).myBury, isEmpty);
      expect(table.view(1).myBury, cards('AC AS'));
    });

    test('the stealer never sees the blind or the bury', () {
      table.decline(2);
      expect(table.steal(3), isA<Accepted>());
      expect(table.view(3).hand, cards('JS JH AD 10D KD AH'));
    });

    test('a steal dissolves the partnership', () {
      table.decline(2);
      expect(table.steal(3), isA<Accepted>());
      expect(table.view(2).isIPartner, isFalse);
    });

    test('stealing out of turn is rejected', () {
      expect(table.steal(0), isA<Rejected>());
      expect(table.decline(3), isA<Rejected>());
    });

    test('the player left of the dealer still leads', () {
      table.decline(2);
      expect(table.steal(3), isA<Accepted>());
      expect(table.acting, 1);
    });
  });

  group('no steal is offered', () {
    test('when the picker chops', () {
      table.pick(1);
      table.bury(1, cards('AC AS'), chop: true);
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
    });

    test('when the dealer picks, because nobody is left to ask', () {
      table.pass(1);
      table.pass(2);
      table.pass(3);
      table.pick(0);
      table.bury(0, cards('9D 8D'));
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
    });

    test('to players who already passed', () {
      table.pass(1);
      table.pass(2);
      table.pick(3);
      table.bury(3, cards('9D 8D'));
      expect(table.acting, 0);
      table.decline(0);
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
    });

    test('when the config switches stealing off', () {
      table = Table.dealt([
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(isStealTheBlindEnabled: false));
      table.pick(1);
      table.bury(1, cards('AC AS'));
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
    });

    test('and steal commands are then rejected', () {
      table.pick(1);
      table.bury(1, cards('AC AS'), chop: true);
      expect(table.steal(2), isA<Rejected>());
    });
  });

  group('playing a trick', () {
    setUp(() {
      table.pick(1);
      table.bury(1, cards('AC AS'));
      table.declineAllSteals();
      table.snapshots.clear();
    });

    test('the player left of the dealer leads', () {
      expect(table.acting, 1);
    });

    test('a played card leaves the hand and lands on the table', () {
      table.play(1, card('QC'));
      expect(table.view(1).hand, isNot(contains(card('QC'))));
      expect(table.seen(1, by: 0).cardPlayed, card('QC'));
    });

    test('the view lists the trick in the order played', () {
      table.play(1, card('QC'));
      table.play(2, card('QD'));
      final phase = table.phase as TrickPlayPhaseViewDto;
      expect(phase.trick.map((p) => p.playerId.value), [1, 2]);
      expect(phase.trick.map((p) => p.card), cards('QC QD'));
    });

    test('the view names the fail suit led, and nothing for trump', () {
      table.play(1, card('QC'));
      expect((table.phase as TrickPlayPhaseViewDto).leadSuit, isNull);
    });

    test('each player is told which of their cards are legal', () {
      table.play(1, card('QC'));
      final phase = table.view(2).phase as TrickPlayPhaseViewDto;
      expect(phase.legalCards, cards('QD JC JD'));
    });

    test('a card that does not follow suit is rejected', () {
      table.play(1, card('QC'));
      expect(table.play(2, card('10C')), isA<Rejected>());
      expect(table.acting, 2);
    });

    test('playing out of turn is rejected', () {
      expect(table.play(2, card('JD')), isA<Rejected>());
    });

    test('the fourth card shows the finished trick, then the next lead', () {
      table.playOneTrick();
      expect(table.phaseNames, [
        'TrickPlay',
        'TrickPlay',
        'TrickPlay',
        'TrickResult',
        'TrickPlay',
      ]);
    });

    test('the finished trick shows all four cards and the winner', () {
      table.playOneTrick();
      final result = table.snapshots[3];
      final phase = result.phase as TrickResultPhaseViewDto;
      expect(phase.cardPlayed, card('KC'));
      expect(phase.trickWinnerId.value, 1);
      expect(result.opponents.map((o) => o.cardPlayed), cards('QC QD JS'));
      expect(result.isMyTurnToAct, isFalse);
    });

    test('the winner leads the next trick to an empty table', () {
      table.playOneTrick();
      expect(table.acting, 1);
      expect(table.view(0).opponents.map((o) => o.cardPlayed), [
        null,
        null,
        null,
      ]);
    });

    test('taken tricks are kept as public history', () {
      table.playOneTrick();
      final phase = table.phase as TrickPlayPhaseViewDto;
      expect(phase.history.single.winnerId.value, 1);
      expect(phase.history.single.points, 12);
      expect(phase.history.single.plays.map((p) => p.card), [
        ...cards('QC QD JS KC'),
      ]);
    });
  });

  group('who the partner is', () {
    setUp(() {
      table.pick(1);
      table.bury(1, cards('AC AS'));
      table.declineAllSteals();
    });

    test('is known to the partner from the start', () {
      expect(table.view(2).isIPartner, isTrue);
    });

    test('is hidden from everyone else, the picker included', () {
      for (final seat in [0, 1, 3]) {
        expect(table.seen(2, by: seat).isPartner, isFalse);
      }
    });

    test('stays hidden while the partner plays other cards', () {
      table.play(1, card('QC'));
      table.play(2, card('QD'));
      expect(table.seen(2, by: 0).isPartner, isFalse);
    });

    test('is revealed to the table when the J♦ is played', () {
      table.play(1, card('QC'));
      table.play(2, card('JD'));
      for (final seat in [0, 1, 3]) {
        expect(table.seen(2, by: seat).isPartner, isTrue);
      }
    });
  });

  group('finishing a hand', () {
    setUp(() {
      table.pick(1);
      table.bury(1, cards('AC AS'));
      table.declineAllSteals();
      for (var i = 0; i < 5; i++) {
        table.playOneTrick();
      }
      table.snapshots.clear();
      table.playOneTrick();
    });

    test('shows the last trick, the settlement, then the next deal', () {
      expect(table.phaseNames.sublist(3), [
        'TrickResult',
        'HandResult',
        'Pick',
      ]);
    });

    test('settles the hand for the picker and partner', () {
      final phase = table.snapshots[4].phase as HandResultPhaseViewDto;
      // 91 or more: each defender pays two.
      expect(phase.results.map((r) => r.handPoints), [-2, 2, 2, -2]);
      expect(phase.pickingSideCardPoints, 102);
      expect(phase.isNoTrickPenalty, isFalse);
    });

    test('names the partner in the settlement', () {
      final settlement = table.snapshots[4];
      expect(
        settlement.opponents.firstWhere((o) => o.id.value == 2).isPartner,
        isTrue,
      );
    });

    test('nobody is asked to act on the settlement', () {
      expect(table.snapshots[4].isMyTurnToAct, isFalse);
    });

    test('the deal passes to the left', () {
      expect(table.view(1).isIDealer, isTrue);
      expect(table.acting, 2);
    });

    test('the next hand starts clean', () {
      final view = table.view(0);
      expect(view.hand, hasLength(6));
      expect(view.isIPicker, isFalse);
      expect(view.opponents.any((o) => o.isPicker || o.isPassed), isFalse);
    });
  });

  group('the engine plays a certain ending itself', () {
    /// Seat 1 picks holding the six highest trump.
    const topTrumpDeal =
        '9C KC 9S KS 9H KH '
        'QC 7D QS QH QD JC '
        'JD AC 10C 10S 10H AS '
        'JS JH AD 10D KD AH '
        '9D 8D';

    Table startedWith(GameConfig config) {
      final started = Table.dealt([topTrumpDeal], config: config);
      started.pick(1);
      started.bury(1, cards('9D 8D'));
      started.declineAllSteals();
      return started;
    }

    test('a lay down plays out the hand after the first trick, every trick '
        'shown in turn, then the settlement', () {
      // Given
      final laidDown = startedWith(GameConfig.spitzer4(isAutoLayDown: true));
      laidDown.snapshots.clear();

      // When
      laidDown.playOneTrick();

      // Then
      expect(laidDown.phaseNames.sublist(3), [
        'TrickResult',
        for (var i = 0; i < 5; i++) 'TrickResult',
        'HandResult',
        'Pick',
      ]);
      final layDowns = [
        for (final s in laidDown.snapshots)
          if (s.phase case TrickResultPhaseViewDto(:final layingDownId))
            layingDownId?.value,
      ];
      expect(layDowns, [null, 1, 1, 1, 1, 1]);
    });

    test('the last trick plays itself after the fifth', () {
      // Given
      final table = startedWith(
        GameConfig.spitzer4(isLastTrickAutoPlayed: true),
      );
      for (var i = 0; i < 4; i++) {
        table.playOneTrick();
      }
      table.snapshots.clear();

      // When
      table.playOneTrick();

      // Then
      expect(table.phaseNames.sublist(3), [
        'TrickResult',
        'TrickResult',
        'HandResult',
        'Pick',
      ]);
    });
  });

  group('a whole game', () {
    setUp(() {
      table = Table.dealt([
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(roundsPerGame: 1));
    });

    test('carries the running total from hand to hand', () {
      table.playWholeHand();
      table.playWholeHand();
      final settlements = table.snapshots
          .map((s) => s.phase)
          .whereType<HandResultPhaseViewDto>()
          .toList();
      for (var seat = 0; seat < 4; seat++) {
        expect(
          settlements[1].results[seat].runningTotal,
          settlements[0].results[seat].handPoints +
              settlements[1].results[seat].handPoints,
        );
      }
    });

    test('every player deals once per round, then the game ends', () {
      final dealers = <int>[];
      for (var hand = 0; hand < 4; hand++) {
        dealers.add(
          [
            for (var seat = 0; seat < 4; seat++)
              if (table.view(seat).isIDealer) seat,
          ].single,
        );
        table.playWholeHand();
      }
      expect(dealers, [0, 1, 2, 3]);
      expect(table.phase, isA<GameResultPhaseViewDto>());
    });

    test('the last hand shows its settlement before the final standings', () {
      for (var hand = 0; hand < 4; hand++) {
        table.playWholeHand();
      }
      expect(table.phaseNames.sublist(table.phaseNames.length - 2), [
        'HandResult',
        'GameResult',
      ]);
    });

    test('the final standings are the running totals and sum to zero', () {
      for (var hand = 0; hand < 4; hand++) {
        table.playWholeHand();
      }
      final phase = table.phase as GameResultPhaseViewDto;
      final lastHand = table.snapshots
          .map((s) => s.phase)
          .whereType<HandResultPhaseViewDto>()
          .last;
      expect(
        phase.standings.map((s) => s.runningTotal),
        lastHand.results.map((r) => r.runningTotal),
      );
      expect(phase.standings.fold<int>(0, (a, s) => a + s.runningTotal), 0);
      expect(phase.endedOnPassedOutHand, isFalse);
    });

    test('a finished game accepts no more commands', () {
      for (var hand = 0; hand < 4; hand++) {
        table.playWholeHand();
      }
      expect(table.acting, isNull);
      for (var seat = 0; seat < 4; seat++) {
        expect(table.pass(seat), isA<Rejected>());
        expect(table.pick(seat), isA<Rejected>());
      }
    });
  });

  group('a K♦ cut', () {
    test('makes the hand a doubles hand, announced to everyone', () {
      table = Table.dealt([kingCutDeal]);

      for (var seat = 0; seat < 4; seat++) {
        expect(table.view(seat).isDoublesHand, isTrue);
        expect(table.view(seat).isCutCardDoubles, isTrue);
      }
    });

    test('starts a round of four doubles hands', () {
      table = Table.dealt([
        kingCutDeal,
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(roundsPerGame: 2));

      expect(table.view(0).queuedDoublesHands, 3);
      final doubles = <bool>[];
      for (var hand = 0; hand < 5; hand++) {
        doubles.add(table.view(0).isDoublesHand);
        table.playWholeHand();
      }
      expect(doubles, [true, true, true, true, false]);
    });

    test('is only the dealer\'s last card', () {
      // Seat 3 holds the K♦ here, but seat 0 deals.
      expect(table.view(0).isCutCardDoubles, isFalse);
      expect(table.view(0).isDoublesHand, isFalse);
    });

    test('stacks a round behind doubles already queued', () {
      table = Table.dealt([
        strongSeatOneDeal,
        kingCutDeal,
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(roundsPerGame: 2));

      table.everyonePasses();
      expect(table.view(0).queuedDoublesHands, 4);
      final doubles = <bool>[];
      for (var hand = 0; hand < 6; hand++) {
        doubles.add(table.view(0).isDoublesHand);
        table.playWholeHand();
      }
      expect(doubles, [true, true, true, true, true, false]);
    });

    test('can be switched off in the config', () {
      table = Table.dealt([
        kingCutDeal,
      ], config: GameConfig.spitzer4(isRoundOfDoublesCutEnabled: false));

      expect(table.view(0).isCutCardDoubles, isFalse);
      expect(table.view(0).isDoublesHand, isFalse);
    });
  });

  group('when everyone passes', () {
    setUp(() {
      table = Table.dealt([
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(roundsPerGame: 1));
    });

    test('the table sees the pass-out, then a fresh deal', () {
      table.everyonePasses();
      expect(table.phaseNames.sublist(3), ['AllPass', 'Pick']);
    });

    test('the same dealer deals again', () {
      table.everyonePasses();
      expect(table.view(0).isIDealer, isTrue);
      expect(table.acting, 1);
    });

    test('the redeal is a doubles hand', () {
      table.everyonePasses();
      expect(table.view(0).isDoublesHand, isTrue);
    });

    test('a doubles hand pays double', () {
      table.everyonePasses();
      table.playWholeHand();
      final settlement = table.snapshots
          .map((s) => s.phase)
          .whereType<HandResultPhaseViewDto>()
          .single;
      // The picker's side takes 91 or more: a win of two, doubled.
      expect(settlement.results.map((r) => r.handPoints), [-4, 4, 4, -4]);
    });

    test('one pass-out doubles one hand only', () {
      table.everyonePasses();
      table.playWholeHand();
      expect(table.view(0).isDoublesHand, isFalse);
    });

    test('passing out a doubles hand queues another one behind it', () {
      table.everyonePasses();
      table.everyonePasses();
      expect(table.view(0).isDoublesHand, isTrue);
      table.playWholeHand();
      expect(table.view(0).isDoublesHand, isTrue);
      table.playWholeHand();
      expect(table.view(0).isDoublesHand, isFalse);
    });

    test('a queued doubles hand still pays only double', () {
      table.everyonePasses();
      table.everyonePasses();
      table.playWholeHand();
      final settlement = table.snapshots
          .map((s) => s.phase)
          .whereType<HandResultPhaseViewDto>()
          .single;
      expect(settlement.results.map((r) => r.handPoints.abs()), [4, 4, 4, 4]);
    });

    test('a passed-out hand does not use up one of the game\'s hands', () {
      table.everyonePasses();
      for (var hand = 0; hand < 3; hand++) {
        table.playWholeHand();
      }
      expect(table.phase, isA<PickPhaseViewDto>());
      table.playWholeHand();
      expect(table.phase, isA<GameResultPhaseViewDto>());
    });

    test('the dealer moves on once a hand is finally played', () {
      table.everyonePasses();
      table.playWholeHand();
      expect(table.view(1).isIDealer, isTrue);
    });

    test('on the final hand the game ends instead of redealing', () {
      for (var hand = 0; hand < 3; hand++) {
        table.playWholeHand();
      }
      table.snapshots.clear();
      table.everyonePasses();

      expect(table.phaseNames.last, 'GameResult');
      expect(table.phaseNames, isNot(contains('AllPass')));
      final phase = table.phase as GameResultPhaseViewDto;
      expect(phase.endedOnPassedOutHand, isTrue);
    });
  });

  group('when the game is set to play out queued doubles', () {
    final config = GameConfig.spitzer4(
      roundsPerGame: 1,
      gameEnd: GameEndRule.playOutDoubles,
    );

    /// Seat 3 deals the fourth hand, and its last card — the cut — is K♦.
    const lateKingCut =
        '9C KC 9S KS 9H KH '
        'QC 7D QS QH AC AS '
        'JD QD JC 10C 10S 10H '
        'JS JH AD 10D AH KD '
        '9D 8D';

    test('a passed-out last hand is redealt as doubles', () {
      table = Table.dealt([strongSeatOneDeal], config: config);
      for (var hand = 0; hand < 3; hand++) {
        table.playWholeHand();
      }
      table.everyonePasses();

      expect(table.phase, isA<PickPhaseViewDto>());
      expect(table.view(0).isDoublesHand, isTrue);
      table.playWholeHand();
      expect(table.phase, isA<GameResultPhaseViewDto>());
    });

    test('extra hands are dealt until no doubles remain', () {
      table = Table.dealt([
        strongSeatOneDeal,
        strongSeatOneDeal,
        strongSeatOneDeal,
        lateKingCut,
        strongSeatOneDeal,
      ], config: config);
      var hands = 0;
      while (table.phase is! GameResultPhaseViewDto) {
        table.playWholeHand();
        hands++;
      }

      expect(hands, 4 + 3);
    });

    test('the extra hands keep passing the deal to the left', () {
      table = Table.dealt([
        strongSeatOneDeal,
        strongSeatOneDeal,
        strongSeatOneDeal,
        lateKingCut,
        strongSeatOneDeal,
      ], config: config);
      for (var hand = 0; hand < 4; hand++) {
        table.playWholeHand();
      }

      expect(table.view(0).isIDealer, isTrue);
      expect(table.view(0).isDoublesHand, isTrue);
    });
  });

  test('by default, doubles still queued at the end are dropped', () {
    const lateKingCut =
        '9C KC 9S KS 9H KH '
        'QC 7D QS QH AC AS '
        'JD QD JC 10C 10S 10H '
        'JS JH AD 10D AH KD '
        '9D 8D';
    table = Table.dealt([
      strongSeatOneDeal,
      strongSeatOneDeal,
      strongSeatOneDeal,
      lateKingCut,
    ], config: GameConfig.spitzer4(roundsPerGame: 1));
    for (var hand = 0; hand < 4; hand++) {
      table.playWholeHand();
    }

    expect(table.phase, isA<GameResultPhaseViewDto>());
  });

  group('at a Leaster table, when everyone passes', () {
    final config = GameConfig.spitzer4(
      roundsPerGame: 1,
      allPass: AllPassRule.leaster,
    );

    setUp(() => table = Table.dealt([strongSeatOneDeal], config: config));

    test('the same hand is played, led by the player left of the dealer', () {
      final hand = table.view(1).hand;
      table.everyonePasses();

      expect(table.phase, isA<TrickPlayPhaseViewDto>());
      expect(table.acting, 1);
      expect(table.view(1).hand, hand);
      expect(table.view(2).isLeaster, isTrue);
    });

    test('nobody picks, so nobody is the picker', () {
      table.everyonePasses();

      expect(table.view(0).opponents.any((o) => o.isPicker), isFalse);
    });

    test('no doubles hand is queued', () {
      table.everyonePasses();

      expect(table.view(0).isDoublesHand, isFalse);
      expect(table.view(0).queuedDoublesHands, 0);
    });

    test('the result names the winner and shows the blind', () {
      table.everyonePasses();
      table.playOutHand();

      final result = table.snapshots
          .map((s) => s.phase)
          .whereType<LeasterResultPhaseViewDto>()
          .single;
      expect(result.blind, cards('9D 8D'));
      expect(
        result.results.map((r) => r.handPoints).reduce((a, b) => a + b),
        0,
      );
    });

    test('the Leaster counts as a hand and the deal moves on', () {
      table.everyonePasses();
      table.playOutHand();

      expect(table.phase, isA<PickPhaseViewDto>());
      expect(table.view(1).isIDealer, isTrue);
    });

    test('a Leaster on the last hand is played, then the game ends', () {
      for (var hand = 0; hand < 3; hand++) {
        table.playWholeHand();
      }
      table.everyonePasses();
      expect(table.phase, isA<TrickPlayPhaseViewDto>());
      table.playOutHand();

      expect(table.phase, isA<GameResultPhaseViewDto>());
      expect(
        (table.phase as GameResultPhaseViewDto).endedOnPassedOutHand,
        isFalse,
      );
    });

    test('the rules AI can play a whole Leaster', () {
      table.everyonePasses();

      final ai = const AiFactory().createAi(AiKind.rules, config, seed: 1);
      for (var card = 0; card < 24; card++) {
        final seat = table.acting!;
        table.session.submit(ai.decidePlay(table.view(seat)));
      }
      expect(
        table.snapshots
            .map((s) => s.phase)
            .whereType<LeasterResultPhaseViewDto>(),
        hasLength(1),
      );
    });
  });

  group('at a scrap-and-redeal table, when everyone passes', () {
    final config = GameConfig.spitzer4(
      roundsPerGame: 1,
      allPass: AllPassRule.redeal,
    );

    setUp(() => table = Table.dealt([strongSeatOneDeal], config: config));

    test('the same dealer redeals', () {
      table.everyonePasses();

      expect(table.phaseNames.sublist(3), ['AllPass', 'Pick']);
      expect(table.view(0).isIDealer, isTrue);
    });

    test('the redeal is not a doubles hand', () {
      table.everyonePasses();

      expect(table.view(0).isDoublesHand, isFalse);
      expect(table.view(0).queuedDoublesHands, 0);
    });

    test('the pass-out is announced as a plain redeal', () {
      table.everyonePasses();

      final passOut = table.snapshots
          .map((s) => s.phase)
          .whereType<AllPassPhaseViewDto>()
          .single;
      expect(passOut.isRedealDoubles, isFalse);
    });

    test('the scrapped hand does not count as one of the game\'s hands', () {
      table.everyonePasses();
      for (var hand = 0; hand < 3; hand++) {
        table.playWholeHand();
      }

      expect(table.phase, isA<PickPhaseViewDto>());
    });

    test('a passed-out last hand is redealt, not the end of the game', () {
      for (var hand = 0; hand < 3; hand++) {
        table.playWholeHand();
      }
      table.everyonePasses();

      expect(table.phase, isA<PickPhaseViewDto>());
      table.playWholeHand();
      expect(table.phase, isA<GameResultPhaseViewDto>());
    });
  });

  test('a doubles table announces its redeal as doubles', () {
    table.everyonePasses();

    final passOut = table.snapshots
        .map((s) => s.phase)
        .whereType<AllPassPhaseViewDto>()
        .single;
    expect(passOut.isRedealDoubles, isTrue);
  });

  group('a game of a set number of hands', () {
    test('a one-hand game ends once its hand is settled', () {
      // Given
      table = Table.dealt([
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(handsPerGame: 1));

      // When
      table.playWholeHand();

      // Then
      expect(table.phaseNames.sublist(table.phaseNames.length - 2), [
        'HandResult',
        'GameResult',
      ]);
    });

    test('the hands left count from the set number, not the rounds', () {
      // When
      table = Table.dealt([
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(roundsPerGame: 4, handsPerGame: 3));

      // Then
      expect(table.view(0).handsRemaining, 3);
    });

    test('a passed-out last hand ends the game when passing makes doubles', () {
      // Given
      table = Table.dealt([
        strongSeatOneDeal,
      ], config: GameConfig.spitzer4(handsPerGame: 1));

      // When
      table.everyonePasses();

      // Then
      expect(table.phase, isA<GameResultPhaseViewDto>());
    });

    test('a passed-out hand that is thrown out and redealt does not end a '
        'one-hand game', () {
      // Given
      table = Table.dealt(
        [strongSeatOneDeal, strongSeatOneDeal],
        config: GameConfig.spitzer4(
          handsPerGame: 1,
          allPass: AllPassRule.redeal,
        ),
      );

      // When
      table.everyonePasses();

      // Then
      expect(table.phase, isA<PickPhaseViewDto>());
    });
  });
}
