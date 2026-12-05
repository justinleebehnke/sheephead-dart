import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _ah = Card(Suit.hearts, Rank.ace);
const _sevenD = Card(Suit.diamonds, Rank.seven);
const _qc = Card(Suit.clubs, Rank.queen);

void main() {
  test('the first card of the deck is shown first', () {
    // Given
    final drill = PointsDrill(const [_ah, _qc], _trump);

    // Then
    expect((drill.current, drill.remaining), (_ah, 2));
  });

  test('an ace is worth 11', () {
    // Given
    final drill = PointsDrill(const [_ah], _trump);

    // When
    final isRight = drill.answer(11);

    // Then
    expect((isRight, drill.mistakes, drill.current), (true, 0, null));
  });

  test('the 7 of diamonds is worth nothing, strong as it is', () {
    // Given
    final drill = PointsDrill(const [_sevenD, _qc], _trump);

    // When
    final isRight = drill.answer(4);

    // Then
    expect((isRight, drill.mistakes, drill.current), (false, 1, _qc));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = PointsDrill(const <Card>[], _trump);

    // When
    final isRight = drill.answer(0);

    // Then
    expect((isRight, drill.mistakes), (false, 0));
  });
}
