import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const PickQuestion _question = (
  hand: [
    Card(Suit.clubs, Rank.queen),
    Card(Suit.diamonds, Rank.seven),
    Card(Suit.spades, Rank.queen),
    Card(Suit.hearts, Rank.queen),
    Card(Suit.clubs, Rank.jack),
    Card(Suit.hearts, Rank.ace),
  ],
  seat: 0,
  isSeatShown: false,
  isPick: true,
  count: 32,
  need: 21,
  values: [9, 7, 7, 5, 5, 1],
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

  test('picking a hand the AI picks is right and moves on', () {
    // Given
    final drill = PickDrill(_FakeMaker(), PickLevel.basic, 1);

    // When
    final isRight = drill.answer(isPick: true);

    // Then
    expect((isRight, drill.mistakes, drill.current), (true, 0, null));
  });

  test('passing a hand the AI picks is a mistake', () {
    // Given
    final drill = PickDrill(_FakeMaker(), PickLevel.basic, 2);

    // When
    final isRight = drill.answer(isPick: false);

    // Then
    expect((isRight, drill.mistakes, drill.remaining), (false, 1, 1));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = PickDrill(_FakeMaker(), PickLevel.basic, 0);

    // When
    final isRight = drill.answer(isPick: true);

    // Then
    expect((isRight, drill.mistakes), (false, 0));
  });
}
