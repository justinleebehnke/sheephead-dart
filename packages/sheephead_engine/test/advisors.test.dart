import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

const _id = PlayerId(1);

PlayerViewDto _view(
  String hand,
  PhaseViewDto phase, {
  bool isMyTurn = true,
  List<SeatedPlayer> opponents = const [],
}) => PlayerViewDto(
  id: _id,
  hand: cards(hand),
  opponents: opponents,
  isMyTurnToAct: isMyTurn,
  phase: phase,
);

/// A steal offer after [passes] players passed and the next one picked.
PlayerViewDto _offer(String hand, {required int passes}) => _view(
  hand,
  const StealPhaseViewDto(),
  opponents: [
    for (var i = 0; i < 3; i++)
      SeatedPlayer(
        id: PlayerId(i + 2),
        seat: RelativeSeat.values[i],
        isPassed: i < passes,
        isDealer: false,
        isPicker: i == passes,
        isGoingAlone: false,
      ),
  ],
);

/// Toward stealing, every queen counts 10 and anything else 0; toward
/// picking, nothing counts.
class _QueenCounter implements IPickCounter {
  @override
  int value(Card card) => 0;

  @override
  int stealValue(Card card) => card.rank == Rank.queen ? 10 : 0;

  @override
  int need(int seat, List<Card> hand) => 0;

  @override
  int timidNeed(int seat, List<Card> hand) => 0;

  @override
  String workings(List<Card> hand) => 'the workings';

  @override
  int stealNeed(int pickerSeat) => 30 - 10 * pickerSeat;

  @override
  String scale() => 'the scale';

  @override
  String stealScale() => 'the steal scale';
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

class _CommandAdvisor implements IAdvisor {
  _CommandAdvisor(this._command);

  final CommandDto Function(PlayerId) _command;

  @override
  AdviceDto? advise(PlayerViewDto view) =>
      AdviceDto(command: _command(view.id), summary: '', reasons: const []);
}

void main() {
  final config = GameConfig.spitzer4();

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

  group('StealAdvisor', () {
    final advisor = StealAdvisor(_QueenCounter());

    test('steals when the hand counts the threshold', () {
      // When
      final advice = advisor.advise(
        _view('QC 7D QS QH', const StealPhaseViewDto()),
      );

      // Then
      expect((advice.command as StealCommandDto).playerId, _id);
      expect(advice.summary, 'Steal the blind');
    });

    test('declines below it, saying how far short the count is', () {
      // When
      final advice = advisor.advise(
        _view('QC QS 7D', const StealPhaseViewDto()),
      );

      // Then
      expect((advice.command as DeclineStealCommandDto).playerId, _id);
      expect(advice.reasons.first, contains('Your count is 20'));
      expect(advice.reasons.first, contains('steal at 30'));
    });

    test('needs what the counter asks for the seat that picked', () {
      // Given: a hand that counts 20, short from first seat, enough later

      // When
      final steals = [
        for (var passes = 0; passes < 3; passes++)
          advisor.advise(_offer('QC QS 7D', passes: passes)).command
              is StealCommandDto,
      ];

      // Then
      expect(steals, [false, true, true]);
    });

    test('says which seat picked', () {
      // When
      final reasons = [
        for (var passes = 0; passes < 3; passes++)
          advisor.advise(_offer('QC QS 7D', passes: passes)).reasons.first,
      ];

      // Then
      expect(reasons, [
        contains('First seat picked, so steal at 30 or more'),
        contains('Second seat picked, so steal at 20 or more'),
        contains('Third seat picked, so steal at 10 or more'),
      ]);
    });

    test('explains the count', () {
      // When
      final advice = advisor.advise(_view('QC', const StealPhaseViewDto()));

      // Then
      expect(advice.reasons.last, 'the steal scale');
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
      pick: _CommandAdvisor((id) => PickCommandDto(id)),
      bury: _CommandAdvisor(
        (id) =>
            BuryCommandDto(playerId: id, cards: cards('9C 9S'), chop: false),
      ),
      steal: _CommandAdvisor((id) => StealCommandDto(id)),
      play: _CommandAdvisor(
        (id) => PlayCardCommandDto(playerId: id, card: cards('QC').single),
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
