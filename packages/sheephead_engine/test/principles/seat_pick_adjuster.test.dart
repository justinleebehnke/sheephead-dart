import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

class _Fixed implements IAdvisor {
  _Fixed({required this.pick});

  final bool pick;

  @override
  AdviceDto? advise(PlayerViewDto view) => AdviceDto(
    command: pick ? PickCommandDto(view.id) : PassCommandDto(view.id),
    summary: pick ? 'Pick' : 'Pass',
    reasons: const ['inner'],
  );
}

/// Strength is the number of cards in hand.
class _Count implements IHandEvaluator {
  @override
  int strength(List<Card> hand) => hand.length;

  @override
  int cardStrength(Card card) => 1;
}

PlayerViewDto _view(String hand, {required int passes}) => PlayerViewDto(
  id: const PlayerId(0),
  hand: cards(hand),
  isMyTurnToAct: true,
  phase: const PickPhaseViewDto(),
  opponents: [
    for (var i = 1; i <= 3; i++)
      SeatedPlayer(
        id: PlayerId(i),
        seat: RelativeSeat.values[i - 1],
        isPassed: i <= passes,
        isDealer: false,
        isPicker: false,
        isGoingAlone: false,
      ),
  ],
);

AdviceDto _advise(IAdvisor inner, String hand, {required int passes}) =>
    SeatPickAdjuster(
      inner,
      _Count(),
      GameConfig.spitzer4(),
      latePickStrength: 3,
      partnerCardStrength: 5,
      dealerPartnerCardStrength: 4,
    ).advise(_view(hand, passes: passes))!;

void main() {
  test('the dealer and the third seat pick a hand strong enough', () {
    expect(
      _advise(_Fixed(pick: false), 'QC 9S 9H', passes: 3).command,
      isA<PickCommandDto>(),
    );
    expect(
      _advise(_Fixed(pick: false), 'QC 9S 9H', passes: 2).command,
      isA<PickCommandDto>(),
    );
  });

  test('the first two seats keep the inner decision', () {
    final advice = _advise(_Fixed(pick: false), 'QC 9S 9H', passes: 1);
    expect(advice.command, isA<PassCommandDto>());
    expect(advice.reasons, ['inner']);
  });

  test('a late seat still passes a hand below the bar', () {
    expect(
      _advise(_Fixed(pick: false), 'QC 9S', passes: 3).command,
      isA<PassCommandDto>(),
    );
  });

  test('holding the J♦ needs more strength, and says why', () {
    final advice = _advise(_Fixed(pick: true), 'JD 9S 9H 9C', passes: 0);
    expect(advice.command, isA<PassCommandDto>());
    expect(advice.reasons.join(' '), contains('go alone'));
  });

  test('the dealer needs less to pick with the J♦', () {
    expect(
      _advise(_Fixed(pick: true), 'JD 9S 9H 9C', passes: 3).command,
      isA<PickCommandDto>(),
    );
    expect(
      _advise(_Fixed(pick: true), 'JD 9S 9H 9C QC', passes: 0).command,
      isA<PickCommandDto>(),
    );
  });

  test('a lone pick mentions going alone', () {
    final advice = _advise(_Fixed(pick: true), 'JD 9S 9H 9C QC', passes: 0);
    expect(advice.reasons.last, contains('play alone'));
  });

  test('by default the J♦ needs 11, or 9 for the dealer, and late seats 8', () {
    final adjuster = SeatPickAdjuster(
      const _NoInner(),
      HandEvaluator(_config),
      _config,
    );
    expect(adjuster.partnerCardStrength, 11);
    expect(adjuster.dealerPartnerCardStrength, 9);
    expect(adjuster.latePickStrength, 8);
  });
}

final _config = GameConfig.spitzer4();

class _NoInner implements IAdvisor {
  const _NoInner();

  @override
  AdviceDto? advise(PlayerViewDto view) => null;
}
