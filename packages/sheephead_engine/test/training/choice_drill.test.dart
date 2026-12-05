import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const ChoiceQuestion _question = (
  rows: [],
  prompt: 'Can you chop holding the J♦?',
  options: ['Yes', 'No'],
  answers: {1},
  why: 'There is no partner to cut off.',
);

class _FakeMaker implements IChoiceQuestionMaker {
  @override
  List<ChoiceQuestion> make(int count) => List.filled(count, _question);
}

void main() {
  test('it asks the questions the maker makes', () {
    // Given
    final drill = ChoiceDrill(_FakeMaker(), 2);

    // Then
    expect((drill.current, drill.remaining), (_question, 2));
  });

  test('choosing a right option is right and moves on', () {
    // Given
    final drill = ChoiceDrill(_FakeMaker(), 1);

    // When
    final isRight = drill.answer(1);

    // Then
    expect((isRight, drill.mistakes, drill.current), (true, 0, null));
  });

  test('choosing another option is a mistake', () {
    // Given
    final drill = ChoiceDrill(_FakeMaker(), 2);

    // When
    final isRight = drill.answer(0);

    // Then
    expect((isRight, drill.mistakes, drill.remaining), (false, 1, 1));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = ChoiceDrill(_FakeMaker(), 0);

    // When
    final isRight = drill.answer(1);

    // Then
    expect((isRight, drill.mistakes), (false, 0));
  });
}
