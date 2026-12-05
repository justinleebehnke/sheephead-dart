import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _kh = Card(Suit.hearts, Rank.king);
const _nh = Card(Suit.hearts, Rank.nine);
const _jh = Card(Suit.hearts, Rank.jack);
const _ah = Card(Suit.hearts, Rank.ace);

const FollowQuestion _question = (
  lead: _ah,
  hand: [_kh, _nh, _jh],
  legal: [_kh, _nh],
  reason: FollowReason.queenJackIsTrump,
);

class _FakeMaker implements IFollowQuestionMaker {
  @override
  List<FollowQuestion> make(int count) => List.filled(count, _question);
}

void main() {
  test('it asks the questions the maker makes', () {
    // Given
    final drill = FollowDrill(_FakeMaker(), 2);

    // Then
    expect((drill.current, drill.remaining), (_question, 2));
  });

  test('choosing exactly the legal cards is right', () {
    // Given
    final drill = FollowDrill(_FakeMaker(), 1);

    // When
    final isRight = drill.answer({_kh, _nh});

    // Then
    expect((isRight, drill.mistakes, drill.current), (true, 0, null));
  });

  test('leaving out a legal card is a mistake', () {
    // Given
    final drill = FollowDrill(_FakeMaker(), 2);

    // When
    final isRight = drill.answer({_kh});

    // Then
    expect((isRight, drill.mistakes, drill.remaining), (false, 1, 1));
  });

  test('choosing a card that may not be played is a mistake', () {
    // Given
    final drill = FollowDrill(_FakeMaker(), 1);

    // When
    final isRight = drill.answer({_kh, _nh, _jh});

    // Then
    expect((isRight, drill.mistakes), (false, 1));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = FollowDrill(_FakeMaker(), 0);

    // When
    final isRight = drill.answer({_kh});

    // Then
    expect((isRight, drill.mistakes), (false, 0));
  });
}
