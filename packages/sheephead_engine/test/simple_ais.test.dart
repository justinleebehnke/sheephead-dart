import 'dart:math';

import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

const _id = PlayerId(1);

PlayerViewDto _view(PhaseViewDto phase, {String hand = 'QC AC 9S JD KH 10H'}) =>
    PlayerViewDto(
      id: _id,
      hand: cards(hand),
      opponents: const [],
      isMyTurnToAct: true,
      phase: phase,
    );

void main() {
  group('RandomAi', () {
    List<T> sample<T>(T Function(RandomAi ai) decide) => [
      for (var seed = 0; seed < 40; seed++) decide(RandomAi(Random(seed))),
    ];

    test('both picks and passes, always as itself', () {
      final decisions = sample(
        (ai) => ai.decidePick(_view(const PickPhaseViewDto())),
      );
      expect(decisions.whereType<PickCommandDto>(), isNotEmpty);
      expect(decisions.whereType<PassCommandDto>(), isNotEmpty);
      expect(
        decisions.whereType<PickCommandDto>().every((c) => c.playerId == _id),
        isTrue,
      );
    });

    test('both steals and declines', () {
      final decisions = sample(
        (ai) => ai.declareSteal(_view(const StealPhaseViewDto())),
      );
      expect(decisions.whereType<StealCommandDto>(), isNotEmpty);
      expect(decisions.whereType<DeclineStealCommandDto>(), isNotEmpty);
    });

    test('buries two different cards from its own hand', () {
      final view = _view(const BuryPhaseViewDto(isChopAllowed: true));
      for (final bury in sample(
        (ai) => ai.decideBury(view) as BuryCommandDto,
      )) {
        expect(bury.cards.toSet(), hasLength(2));
        expect(view.hand, containsAll(bury.cards));
      }
    });

    test('varies what it buries', () {
      final view = _view(const BuryPhaseViewDto(isChopAllowed: true));
      final firsts = sample(
        (ai) => (ai.decideBury(view) as BuryCommandDto).cards.first,
      );
      expect(firsts.toSet().length, greaterThan(2));
    });

    test('chops only some of the time when chopping is allowed', () {
      final view = _view(const BuryPhaseViewDto(isChopAllowed: true));
      final chops = sample(
        (ai) => (ai.decideBury(view) as BuryCommandDto).chop,
      );
      expect(chops, containsAll([true, false]));
    });

    test('never chops when chopping is not allowed', () {
      final view = _view(
        const BuryPhaseViewDto(isChopAllowed: false),
        hand: 'QC AC 9S KS KH 10H',
      );
      final chops = sample(
        (ai) => (ai.decideBury(view) as BuryCommandDto).chop,
      );
      expect(chops, everyElement(isFalse));
    });

    test('announces exactly when it buries a card that needs it', () {
      final view = _view(
        BuryPhaseViewDto(isChopAllowed: false, announcedBuryCards: cards('JD')),
      );
      for (final bury in sample(
        (ai) => ai.decideBury(view) as BuryCommandDto,
      )) {
        expect(bury.chop, bury.cards.contains(card('JD')));
      }
    });

    test('plays only legal cards, and all of them eventually', () {
      final view = _view(TrickPlayPhaseViewDto(legalCards: cards('AC 9S KH')));
      final played = sample(
        (ai) => (ai.decidePlay(view) as PlayCardCommandDto).card,
      );
      expect(played.toSet(), cards('AC 9S KH').toSet());
    });

    test('the same seed makes the same decisions', () {
      final view = _view(TrickPlayPhaseViewDto(legalCards: cards('AC 9S KH')));
      PlayCardCommandDto decide() =>
          RandomAi(Random(5)).decidePlay(view) as PlayCardCommandDto;
      expect(decide().card, decide().card);
    });
  });

  group('the novice', () {
    test('picks a hand the rules AI always picks, except for a few '
        'blunders', () {
      // Given
      final view = _view(const PickPhaseViewDto(), hand: 'QC 7D QS QH QD JC');

      // When
      final passes = [
        for (var seed = 0; seed < 400; seed++)
          const AiFactory()
              .createAi(AiKind.novice, GameConfig.daily(), seed: seed)
              .decidePick(view),
      ].whereType<PassCommandDto>().length;

      // Then
      expect(passes, inInclusiveRange(20, 80));
    });
  });

  group('the novice\'s blunders', () {
    test('never steal at random, since a beginner does not go alone by '
        'accident', () {
      // Given
      final view = _view(
        const StealPhaseViewDto(),
        hand: '9S 10S KH 10H AH 9H',
      );

      // When
      final steals = [
        for (var seed = 0; seed < 200; seed++)
          const AiFactory()
              .createAi(AiKind.novice, GameConfig.daily(), seed: seed)
              .declareSteal(view),
      ].whereType<StealCommandDto>();

      // Then
      expect(steals, isEmpty);
    });
  });

  group('PassiveAi', () {
    const ai = PassiveAi();

    test('always passes', () {
      final command = ai.decidePick(_view(const PickPhaseViewDto()));
      expect((command as PassCommandDto).playerId, _id);
    });

    test('always declines a steal', () {
      final command = ai.declareSteal(_view(const StealPhaseViewDto()));
      expect((command as DeclineStealCommandDto).playerId, _id);
    });

    test('plays its first legal card', () {
      final command = ai.decidePlay(
        _view(TrickPlayPhaseViewDto(legalCards: cards('9S KH'))),
      );
      expect((command as PlayCardCommandDto).card, card('9S'));
      expect(command.playerId, _id);
    });

    test('buries its first two cards without chopping', () {
      final command =
          ai.decideBury(_view(const BuryPhaseViewDto(isChopAllowed: true)))
              as BuryCommandDto;
      expect(command.cards, cards('QC AC'));
      expect(command.chop, isFalse);
    });

    test('steps around a card it would have to announce', () {
      final command =
          ai.decideBury(
                _view(
                  BuryPhaseViewDto(
                    isChopAllowed: false,
                    announcedBuryCards: cards('JD'),
                  ),
                  hand: 'JD AC 9S KH',
                ),
              )
              as BuryCommandDto;
      expect(command.cards, cards('AC 9S'));
    });
  });
}
