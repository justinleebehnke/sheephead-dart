import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

class _FixedEstimator implements IBlindEstimator {
  _FixedEstimator({this.partner = 0.08, this.twoTrump = 0.75});
  final double partner;
  final double twoTrump;
  int calls = 0;

  @override
  BlindEstimateDto estimate(PlayerViewDto view) {
    calls++;
    return BlindEstimateDto(
      partnerCardChance: partner,
      expectedTrump: 1.7,
      chanceOfTwoTrump: twoTrump,
    );
  }
}

/// Seat 0 deals; [passes] players before the viewer have passed.
PlayerViewDto _view(String hand, {required int passes}) {
  final me = (passes + 1) % 4;
  return PlayerViewDto(
    id: PlayerId(me),
    hand: cards(hand),
    opponents: [
      for (var seat = 0; seat < 4; seat++)
        if (seat != me)
          SeatedPlayer(
            id: PlayerId(seat),
            seat: RelativeSeat.left,
            isPassed: seat >= 1 && seat <= passes,
            isDealer: seat == 0,
            isPicker: false,
            isGoingAlone: false,
          ),
    ],
    isMyTurnToAct: true,
    isIDealer: me == 0,
    phase: const PickPhaseViewDto(),
  );
}

void main() {
  final config = GameConfig.spitzer4();
  const trump = TrumpEvaluator(TrumpOrders.spitzer);

  GuidePickAdvisor advisor([IBlindEstimator? estimator]) => GuidePickAdvisor(
    GuidePickPatterns(config, trump),
    estimator ?? _FixedEstimator(),
    config,
  );

  const strong = 'QC QS 9C 9S 9H KH';
  const lightCanBleed = 'QH JS 9D 8D 9C 9H';
  const lightCannotBleed = 'QH QD 9D 9C 9S 9H';
  const weak = 'QD JH 9D AC 10S KH';

  test('a strong hand is picked from any seat, naming its pattern', () {
    for (var passes = 0; passes < 4; passes++) {
      final advice = advisor().advise(_view(strong, passes: passes));
      expect(advice.command, isA<PickCommandDto>(), reason: 'passes $passes');
      expect(advice.reasons.first, contains('two of the top three trump'));
    }
  });

  test('a weak hand is passed from any seat', () {
    for (var passes = 0; passes < 4; passes++) {
      expect(
        advisor().advise(_view(weak, passes: passes)).command,
        isA<PassCommandDto>(),
      );
    }
  });

  group('a light hand', () {
    test('first in line picks if it can bleed trump at once', () {
      final advice = advisor().advise(_view(lightCanBleed, passes: 0));

      expect(advice.command, isA<PickCommandDto>());
      expect(advice.reasons.join(' '), contains('lead trump'));
    });

    test('first in line passes if it cannot bleed trump', () {
      expect(
        advisor().advise(_view(lightCannotBleed, passes: 0)).command,
        isA<PassCommandDto>(),
      );
    });

    test('a middle seat passes', () {
      for (final passes in [1, 2]) {
        final advice = advisor().advise(_view(lightCanBleed, passes: passes));
        expect(advice.command, isA<PassCommandDto>());
        expect(advice.reasons.join(' '), contains('middle'));
      }
    });

    test('the dealer picks when the passes say the blind is rich', () {
      final advice = advisor().advise(_view(lightCannotBleed, passes: 3));

      expect(advice.command, isA<PickCommandDto>());
      expect(advice.reasons.join(' '), contains('75%'));
    });

    test('the dealer passes when the blind is likely poor', () {
      final advice = advisor(
        _FixedEstimator(twoTrump: 0.3),
      ).advise(_view(lightCannotBleed, passes: 3));

      expect(advice.command, isA<PassCommandDto>());
    });

    test('the dealer passes when the J♦ is too likely in the blind', () {
      final advice = advisor(
        _FixedEstimator(partner: 0.3),
      ).advise(_view(lightCannotBleed, passes: 3));

      expect(advice.command, isA<PassCommandDto>());
      expect(advice.reasons.join(' '), contains('J♦'));
    });
  });

  test('the blind is only estimated when it matters', () {
    final estimator = _FixedEstimator();

    advisor(estimator).advise(_view(strong, passes: 3));
    advisor(estimator).advise(_view(weak, passes: 3));

    expect(estimator.calls, 0);
  });
}
