import 'package:sheephead_sim/sheephead_sim.dart';
import 'package:test/test.dart';

/// Hands by seed. Each seed is played from seat `seed % 4`.
class _FakeOracle implements IHandOracle {
  _FakeOracle(this.hands);
  final Map<int, HandAnalysisDto> hands;
  final analysed = <(int, int)>[];

  @override
  HandAnalysisDto analyse(int seed, int seat) {
    analysed.add((seed, seat));
    return hands[seed]!;
  }
}

/// A hand where the strong players score [ai] and [strong] and novices
/// average [novice] with a [spread].
HandAnalysisDto _hand({
  int ai = 0,
  int? strong,
  double novice = 0,
  double spread = 0,
}) => HandAnalysisDto(
  ai: ai,
  strong: strong ?? ai,
  novice: novice,
  noviceSpread: spread,
  best: ai,
);

/// A dull hand, where skill makes no difference.
final _dull = _hand();

/// The seeds chosen when the candidates are [hands], by seed.
List<int> _chosen(Map<int, HandAnalysisDto> hands) {
  final oracle = _FakeOracle({for (var s = 0; s < 8; s++) s: _dull, ...hands});
  final day = DayChooser(oracle, aiVersion: 'v9').choose('2026-12-04', 0, 8);
  return [for (final hand in day.hands) hand.seed];
}

void main() {
  test('plays each seed once, from seat seed % 4', () {
    // Given
    final oracle = _FakeOracle({for (var s = 10; s < 14; s++) s: _dull});
    final chooser = DayChooser(oracle, aiVersion: 'v9');

    // When
    chooser.choose('2026-12-04', 10, 4);

    // Then
    expect(oracle.analysed, [(10, 2), (11, 3), (12, 0), (13, 1)]);
  });

  test('keeps, for a seat, the hand where strong players beat the novice '
      'by most', () {
    // Given
    final small = _hand(ai: 3, novice: 0);
    final big = _hand(ai: 3, novice: -6);

    // When
    final seeds = _chosen({0: small, 4: big});

    // Then
    expect(seeds.first, 4);
  });

  test('the skill gap is from the weaker of the two strong players, so '
      'both must beat the novice', () {
    // Given
    final split = _hand(ai: 9, strong: -3, novice: -4);
    final agreed = _hand(ai: 1, strong: 1, novice: -3);

    // When
    final seeds = _chosen({0: split, 4: agreed});

    // Then
    expect(seeds.first, 4);
  });

  test('a hand that is mostly luck, novices spread far wider than skill '
      'moves the score, gives way to a smaller gap that is skill', () {
    // Given
    final lucky = _hand(ai: 2, novice: -6, spread: 20);
    final skilful = _hand(ai: 2, novice: -2, spread: 3);

    // When
    final seeds = _chosen({0: lucky, 4: skilful});

    // Then
    expect(seeds.first, 4);
  });

  test('a losing hand is welcome when care saves points: the score\'s '
      'sign does not matter, only the gap', () {
    // Given
    final damageControl = _hand(ai: -2, novice: -6, spread: 2);
    final easyWin = _hand(ai: 6, novice: 5, spread: 1);

    // When
    final seeds = _chosen({0: damageControl, 4: easyWin});

    // Then
    expect(seeds.first, 0);
  });

  test('the day holds at least one losing hand, to play for damage '
      'control, when there is one worth playing', () {
    // Given: every seat's biggest gap is a win; seat 2 has a good losing
    // hand too.
    final hands = {
      for (var s = 0; s < 4; s++) s: _hand(ai: 4, novice: -4, spread: 2),
      6: _hand(ai: -2, novice: -6, spread: 2),
    };

    // When
    final seeds = _chosen(hands);

    // Then
    expect(seeds, [0, 1, 6, 3]);
  });

  test('and at least one winning hand, when there is one worth playing', () {
    // Given
    final hands = {
      for (var s = 0; s < 4; s++) s: _hand(ai: -2, novice: -9, spread: 2),
      5: _hand(ai: 3, novice: -1, spread: 2),
    };

    // When
    final seeds = _chosen(hands);

    // Then
    expect(seeds, [0, 5, 2, 3]);
  });

  test('a gap of exactly 2, and exactly half the novices\' spread, is '
      'worth playing', () {
    // Given: worth playing, so it beats a bigger gap that is mostly luck
    final justEnough = _hand(ai: 2, novice: 0, spread: 4);
    final lucky = _hand(ai: 9, novice: 0, spread: 19);

    // When
    final seeds = _chosen({0: justEnough, 4: lucky});

    // Then
    expect(seeds.first, 0);
  });

  test('a hand is a loss, or a win, only when both strong players agree', () {
    // Given: every seat wins; seat 2's split hand is no loss, so its
    // smaller-gap loss is swapped in.
    final hands = {
      for (var s = 0; s < 4; s++) s: _hand(ai: 4, novice: -4, spread: 2),
      2: _hand(ai: -1, strong: 4, novice: -9, spread: 2),
      6: _hand(ai: -2, novice: -5, spread: 2),
    };

    // When
    final seeds = _chosen(hands);

    // Then
    expect(seeds, [0, 1, 6, 3]);
  });

  test('a split hand is no win either', () {
    // Given: every seat loses; seat 1's split hand is no win, so its
    // smaller-gap win is swapped in.
    final hands = {
      for (var s = 0; s < 4; s++) s: _hand(ai: -2, novice: -9, spread: 2),
      1: _hand(ai: 3, strong: -1, novice: -9, spread: 2),
      5: _hand(ai: 2, novice: -1, spread: 2),
    };

    // When
    final seeds = _chosen(hands);

    // Then
    expect(seeds, [0, 5, 2, 3]);
  });

  test('the day\'s only losing hand is never swapped out for a win', () {
    // Given: seat 0's biggest gap is a loss, the day's only one; its win
    // is the only win on offer, so the day goes without a win.
    final hands = {
      0: _hand(ai: 4, novice: -4, spread: 2),
      4: _hand(ai: -2, novice: -20, spread: 2),
      1: _hand(ai: 0, novice: -9, spread: 2),
      2: _hand(ai: 0, novice: -9, spread: 2),
      3: _hand(ai: 0, novice: -9, spread: 2),
    };

    // When
    final seeds = _chosen(hands);

    // Then
    expect(seeds, [4, 1, 2, 3]);
  });

  test('the day carries its date, the AI it was chosen against, and what '
      'each hand allows', () {
    // Given
    final oracle = _FakeOracle({
      for (var s = 0; s < 4; s++)
        s: const HandAnalysisDto(
          ai: 9,
          strong: 6,
          novice: -13.5,
          noviceSpread: 4,
          best: 18,
        ),
    });
    final chooser = DayChooser(oracle, aiVersion: 'v9');

    // When
    final day = chooser.choose('2026-12-04', 0, 4);

    // Then
    expect(day.date, '2026-12-04');
    expect(day.aiVersion, 'v9');
    final hand = day.hands.first;
    expect([hand.best, hand.ai, hand.novice], [18, 9, -13.5]);
  });
}
