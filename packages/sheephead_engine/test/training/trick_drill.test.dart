import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const TrickQuestion _question = (
  cards: [
    Card(Suit.clubs, Rank.nine),
    Card(Suit.hearts, Rank.ace),
    Card(Suit.spades, Rank.ten),
    Card(Suit.hearts, Rank.king),
  ],
  leader: 0,
  winner: 0,
  reason: TrickReason.nobodyFollowed,
);

class _FakeMaker implements ITrickQuestionMaker {
  @override
  List<TrickQuestion> make(int count) => List.filled(count, _question);
}

void main() {
  test('it asks the questions the maker makes', () {
    // Given
    final drill = TrickDrill(_FakeMaker(), 2);

    // Then
    expect((drill.current, drill.remaining), (_question, 2));
  });

  test('picking the winning card is right and moves on', () {
    // Given
    final drill = TrickDrill(_FakeMaker(), 1);

    // When
    final isRight = drill.answer(0);

    // Then
    expect((isRight, drill.mistakes, drill.current), (true, 0, null));
  });

  test('picking another card is a mistake', () {
    // Given
    final drill = TrickDrill(_FakeMaker(), 2);

    // When
    final isRight = drill.answer(1);

    // Then
    expect((isRight, drill.mistakes, drill.remaining), (false, 1, 1));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = TrickDrill(_FakeMaker(), 0);

    // When
    final isRight = drill.answer(0);

    // Then
    expect((isRight, drill.mistakes), (false, 0));
  });
}
