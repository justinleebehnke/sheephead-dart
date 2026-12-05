import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

PickHand _hand(int count) => (
  hand: const [
    Card(Suit.clubs, Rank.queen),
    Card(Suit.diamonds, Rank.seven),
    Card(Suit.spades, Rank.queen),
    Card(Suit.hearts, Rank.queen),
    Card(Suit.clubs, Rank.jack),
    Card(Suit.hearts, Rank.ace),
  ],
  seat: 0,
  count: count,
  need: 21,
  values: const [9, 7, 7, 5, 5, 1],
);

final PickQuestion _question = (
  hands: [_hand(20), _hand(30)],
  isSeatShown: false,
  safestFirst: const [1, 0],
  scale: 'The count: every trump 5.',
);

class _FakeMaker implements IPickQuestionMaker {
  PickLevel? asked;

  @override
  List<PickQuestion> make(PickLevel level, int count) {
    asked = level;
    return List.filled(count, _question);
  }
}

void main() {
  test('it asks the maker for its level', () {
    // Given
    final maker = _FakeMaker();

    // When
    PickDrill(maker, PickLevel.intermediate, 1);

    // Then
    expect(maker.asked, PickLevel.intermediate);
  });

  test('choosing the hand the AI finds safer agrees with it', () {
    // Given
    final drill = PickDrill(_FakeMaker(), PickLevel.basic, 1);

    // When
    final outOfOrder = drill.answer([1, 0]);

    // Then
    expect((outOfOrder, drill.mistakes, drill.current), (0, 0, null));
  });

  test('choosing the riskier hand is a mistake', () {
    // Given
    final drill = PickDrill(_FakeMaker(), PickLevel.basic, 2);

    // When
    final outOfOrder = drill.answer([0, 1]);

    // Then
    expect((outOfOrder, drill.mistakes, drill.remaining), (1, 1, 1));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = PickDrill(_FakeMaker(), PickLevel.basic, 0);

    // When
    final outOfOrder = drill.answer([1, 0]);

    // Then
    expect((outOfOrder, drill.mistakes), (0, 0));
  });
}
