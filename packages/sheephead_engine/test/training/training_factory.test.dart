import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

class _ReversingShuffler implements IShuffler {
  @override
  List<T> shuffle<T>(List<T> items) => items.reversed.toList();
}

const _factory = TrainingFactory();
const _judge = StrengthJudge(TrumpEvaluator(TrumpOrders.spitzer));
const _sevenD = Card(Suit.diamonds, Rank.seven);

/// Every pair the drill for [stage] asks, answered right to move on.
List<(Card, Card)> _pairsOf(StrengthStage stage) {
  final drill = _factory.strength(
    GameConfig.spitzer4(),
    _ReversingShuffler(),
    stage,
  );
  final pairs = <(Card, Card)>[];
  for (var pair = drill.current; pair != null; pair = drill.current) {
    pairs.add(pair);
    drill.answer(_judge.stronger(pair.$1, pair.$2)!);
  }
  return pairs;
}

Set<String> _labelsOf(StrengthStage stage) => {
  for (final (a, b) in _pairsOf(stage)) ...[a.label, b.label],
};

void main() {
  test('the trump-or-fail drill deals the whole configured deck, shuffled', () {
    // Given
    final config = GameConfig.spitzer4();

    // When
    final drill = _factory.trumpFail(config, _ReversingShuffler());

    // Then
    expect(
      (drill.current, drill.remaining),
      (config.deckComposition.cards.last, 26),
    );
  });

  test('every stage asks between 1 and 12 questions', () {
    // When
    final counts = [
      for (final stage in StrengthStage.values) _pairsOf(stage).length,
    ];

    // Then
    expect(counts, everyElement(inInclusiveRange(1, 12)));
  });

  test('no stage asks a question whose answer depends on the lead', () {
    // When
    final pairs = [for (final s in StrengthStage.values) ..._pairsOf(s)];

    // Then
    expect(pairs.where((p) => _judge.stronger(p.$1, p.$2) == null), isEmpty);
  });

  test('the fail-suit stage asks only about fail cards', () {
    // When
    final labels = _labelsOf(StrengthStage.failSuit);

    // Then
    expect(
      labels.where(
        (l) => l.contains('♦') || l.contains('Q') || l.contains('J'),
      ),
      isEmpty,
    );
  });

  test('the low-diamonds stage uses A 10 K 9 8 of diamonds', () {
    // When
    final labels = _labelsOf(StrengthStage.lowDiamonds);

    // Then
    expect(labels, {'A♦', '10♦', 'K♦', '9♦', '8♦'});
  });

  test('the jacks stage uses jacks and low diamonds only', () {
    // When
    final labels = _labelsOf(StrengthStage.jacks);

    // Then
    expect(
      labels.difference({
        'J♣',
        'J♠',
        'J♥',
        'J♦',
        'A♦',
        '10♦',
        'K♦',
        '9♦',
        '8♦',
      }),
      isEmpty,
    );
  });

  test('the queens stage uses queens and jacks only', () {
    // When
    final labels = _labelsOf(StrengthStage.queens);

    // Then
    expect(labels.where((l) => !l.contains('Q') && !l.contains('J')), isEmpty);
  });

  test('every question in the 7-of-diamonds stage has the 7♦', () {
    // When
    final pairs = _pairsOf(StrengthStage.sevenOfDiamonds);

    // Then
    expect(pairs.where((p) => p.$1 != _sevenD && p.$2 != _sevenD), isEmpty);
  });

  test('the trump showdown asks only close calls between two trump', () {
    // Given
    const trump = TrumpEvaluator(TrumpOrders.spitzer);

    // When
    final gaps = [
      for (final (a, b) in _pairsOf(StrengthStage.trumpShowdown))
        ((trump.trumpRank(a) ?? 99) - (trump.trumpRank(b) ?? -99)).abs(),
    ];

    // Then
    expect(gaps.toSet(), {1, 2});
    expect(gaps, hasLength(12));
  });

  test('the points drill deals the whole configured deck, shuffled', () {
    // Given
    final config = GameConfig.spitzer4();

    // When
    final drill = _factory.points(config, _ReversingShuffler());

    // Then
    expect(
      (drill.current, drill.remaining),
      (config.deckComposition.cards.last, 26),
    );
  });
}
