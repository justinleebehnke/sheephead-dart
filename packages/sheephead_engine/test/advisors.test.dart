import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

const _id = PlayerId(1);

PlayerViewDto _view(String hand, PhaseViewDto phase, {bool isMyTurn = true}) =>
    PlayerViewDto(
      id: _id,
      hand: cards(hand),
      opponents: const [],
      isMyTurnToAct: isMyTurn,
      phase: phase,
    );

/// Strength is simply the number of cards; a card's own strength is 1 for
/// any queen and 0 otherwise.
class _CountingEvaluator implements IHandEvaluator {
  @override
  int strength(List<Card> hand) => hand.length;

  @override
  int cardStrength(Card card) => card.rank == Rank.queen ? 1 : 0;
}

class _FixedAdvisor implements IAdvisor {
  _FixedAdvisor(this.summary);

  final String summary;

  @override
  AdviceDto? advise(PlayerViewDto view) => AdviceDto(
    command: PassCommandDto(view.id),
    summary: summary,
    reasons: const [],
  );
}

void main() {
  final config = GameConfig.spitzer4();
  const trump = TrumpEvaluator(TrumpOrders.spitzer);

  group('HandEvaluator', () {
    final evaluator = HandEvaluator(config);

    test('the five top trump are worth three each', () {
      for (final top in cards('QC 7D QS QH QD')) {
        expect(evaluator.cardStrength(top), 3, reason: top.label);
      }
    });

    test('the jacks are worth two each', () {
      for (final jack in cards('JC JS JH JD')) {
        expect(evaluator.cardStrength(jack), 2, reason: jack.label);
      }
    });

    test('small trump are worth one', () {
      for (final small in cards('AD 10D KD 9D 8D')) {
        expect(evaluator.cardStrength(small), 1, reason: small.label);
      }
    });

    test('a fail ace is worth one and other fail nothing', () {
      expect(evaluator.cardStrength(card('AS')), 1);
      expect(evaluator.cardStrength(card('10S')), 0);
    });

    test('a hand is the sum of its cards', () {
      expect(evaluator.strength(cards('QC JD 8D AS 9H')), 7);
    });

    test('an empty hand has no strength', () {
      expect(evaluator.strength(const []), 0);
    });
  });

  group('PickAdvisor', () {
    final advisor = PickAdvisor(_CountingEvaluator(), threshold: 3);

    test('picks at the threshold', () {
      final advice = advisor.advise(
        _view('QC 7D QS', const PickPhaseViewDto()),
      );
      expect((advice.command as PickCommandDto).playerId, _id);
      expect(advice.summary, 'Pick');
    });

    test('passes just below it, and says what was missing', () {
      final advice = advisor.advise(_view('QC 7D', const PickPhaseViewDto()));
      expect((advice.command as PassCommandDto).playerId, _id);
      expect(advice.summary, 'Pass');
      expect(advice.reasons.single, contains('strength of 2'));
      expect(advice.reasons.single, contains('at least 3'));
    });
  });

  group('StealAdvisor', () {
    final advisor = StealAdvisor(_CountingEvaluator(), threshold: 3);

    test('steals at the threshold', () {
      final advice = advisor.advise(
        _view('QC 7D QS', const StealPhaseViewDto()),
      );
      expect((advice.command as StealCommandDto).playerId, _id);
      expect(advice.summary, 'Steal the blind');
    });

    test('declines below it', () {
      final advice = advisor.advise(_view('QC 7D', const StealPhaseViewDto()));
      expect((advice.command as DeclineStealCommandDto).playerId, _id);
      expect(advice.reasons.single, contains('strength of 2'));
    });
  });

  group('BuryAdvisor', () {
    BuryAdvisor advisor({int chopThreshold = 99}) => BuryAdvisor(
      config,
      trump,
      _CountingEvaluator(),
      chopThreshold: chopThreshold,
    );

    BuryCommandDto buryFor(
      String hand, {
      bool isChopAllowed = true,
      List<Card> announced = const [],
      int chopThreshold = 99,
    }) =>
        advisor(chopThreshold: chopThreshold)
                .advise(
                  _view(
                    hand,
                    BuryPhaseViewDto(
                      isChopAllowed: isChopAllowed,
                      announcedBuryCards: announced,
                    ),
                  ),
                )
                .command
            as BuryCommandDto;

    test('buries fail tens before anything else', () {
      final bury = buryFor('QC 7D QS QH 10C 10S 9H KH');
      expect(bury.cards.toSet(), cards('10C 10S').toSet());
      expect(bury.playerId, _id);
    });

    test('never buries trump while fail is available', () {
      final bury = buryFor('QC 7D QS QH JD 8D 9C 9S');
      expect(bury.cards.toSet(), cards('9C 9S').toSet());
    });

    test('prefers a ten over an ace of a long suit', () {
      final bury = buryFor('QC 7D QS AC KC 9C 10H 10S');
      expect(bury.cards.toSet(), cards('10H 10S').toSet());
    });

    test('prefers a card that empties a suit over one that does not', () {
      // K♥ is alone in its suit; the clubs are four deep.
      final bury = buryFor('QC 7D QS KH KC 9C AC 10C');
      expect(bury.cards, contains(card('KH')));
    });

    test('forced to bury trump, gives up the weakest and keeps the J♦', () {
      final bury = buryFor(
        'QC 7D QS QH JD 8D 9D KD',
        isChopAllowed: false,
        announced: cards('JD'),
      );
      expect(bury.cards.toSet(), cards('8D 9D').toSet());
      expect(bury.chop, isFalse);
    });

    test('does not chop below the threshold', () {
      expect(
        buryFor('QC 7D QS QH 10C 10S 9H KH', chopThreshold: 7).chop,
        isFalse,
      );
    });

    test('chops when the kept cards reach the threshold', () {
      expect(
        buryFor('QC 7D QS QH 10C 10S 9H KH', chopThreshold: 6).chop,
        isTrue,
      );
    });

    test('does not chop when chopping is not allowed', () {
      final bury = buryFor(
        'QC 7D QS QH 10C 10S 9H KH',
        isChopAllowed: false,
        chopThreshold: 6,
      );
      expect(bury.chop, isFalse);
    });

    test('explains each buried card and the chop', () {
      final advice = advisor(chopThreshold: 6).advise(
        _view(
          'QC 7D QS QH 10C 10S 9H KH',
          const BuryPhaseViewDto(isChopAllowed: true),
        ),
      );
      expect(advice.summary, 'Bury 10♣ and 10♠ and chop');
      expect(advice.reasons, hasLength(3));
      expect(advice.reasons.first, contains('banks 10 points'));
      expect(advice.reasons.first, contains('run out of clubs'));
      expect(advice.reasons.last, contains('alone'));
    });

    test('does not claim to void a suit that stays long', () {
      final advice = advisor().advise(
        _view(
          'QC 7D QS 10C KC 9C AC 10S',
          const BuryPhaseViewDto(isChopAllowed: true),
        ),
      );
      final clubReason = advice.reasons.firstWhere((r) => r.contains('10♣'));
      expect(clubReason, isNot(contains('run out')));
      expect(advice.summary, isNot(contains('chop')));
    });

    test('says so when it has to bury trump', () {
      final advice = advisor().advise(
        _view(
          'QC 7D QS QH JC 8D 9D KD',
          const BuryPhaseViewDto(isChopAllowed: true),
        ),
      );
      expect(advice.reasons.first, contains('weakest trump'));
    });
  });

  group('PhaseAdvisor', () {
    final advisor = PhaseAdvisor(
      pick: _FixedAdvisor('pick'),
      bury: _FixedAdvisor('bury'),
      steal: _FixedAdvisor('steal'),
      play: _FixedAdvisor('play'),
    );

    String? summaryFor(PhaseViewDto phase, {bool isMyTurn = true}) =>
        advisor.advise(_view('QC', phase, isMyTurn: isMyTurn))?.summary;

    test('sends each decision to its own advisor', () {
      expect(summaryFor(const PickPhaseViewDto()), 'pick');
      expect(summaryFor(const BuryPhaseViewDto(isChopAllowed: true)), 'bury');
      expect(summaryFor(const StealPhaseViewDto()), 'steal');
      expect(summaryFor(const TrickPlayPhaseViewDto()), 'play');
    });

    test('has nothing to say when it is not the player\'s turn', () {
      expect(summaryFor(const PickPhaseViewDto(), isMyTurn: false), isNull);
    });

    test('has nothing to say about a result frame', () {
      expect(summaryFor(const AllPassPhaseViewDto()), isNull);
      expect(summaryFor(const HandResultPhaseViewDto(results: [])), isNull);
      expect(summaryFor(const GameResultPhaseViewDto(standings: [])), isNull);
      expect(
        summaryFor(
          const TrickResultPhaseViewDto(
            cardPlayed: Card(Suit.clubs, Rank.ace),
            trickWinnerId: _id,
          ),
        ),
        isNull,
      );
    });
  });

  group('AdvisedAi', () {
    final ai = AdvisedAi(
      pick: PickAdvisor(_CountingEvaluator(), threshold: 1),
      bury: BuryAdvisor(config, trump, _CountingEvaluator(), chopThreshold: 99),
      steal: StealAdvisor(_CountingEvaluator(), threshold: 1),
      play: PlayAdvisor(
        const PlayAnalyst(TrickResolver(trump), trump),
        const [],
        const [],
      ),
    );

    test('does what each advisor recommends', () {
      expect(
        ai.decidePick(_view('QC', const PickPhaseViewDto())),
        isA<PickCommandDto>(),
      );
      expect(
        ai.declareSteal(_view('QC', const StealPhaseViewDto())),
        isA<StealCommandDto>(),
      );
      expect(
        ai.decideBury(
          _view('QC 9C 9S', const BuryPhaseViewDto(isChopAllowed: true)),
        ),
        isA<BuryCommandDto>(),
      );
      expect(
        ai.decidePlay(
          _view('QC', TrickPlayPhaseViewDto(legalCards: cards('QC'))),
        ),
        isA<PlayCardCommandDto>(),
      );
    });
  });
}
