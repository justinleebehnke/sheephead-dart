import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);
const _qc = Card(Suit.clubs, Rank.queen);
const _ah = Card(Suit.hearts, Rank.ace);

void main() {
  test('an empty deck is already finished', () {
    // Given
    final drill = TrumpFailDrill(const <Card>[], _trump);

    // Then
    expect(drill.current, isNull);
  });

  test('the first card of the deck is shown first', () {
    // Given
    final drill = TrumpFailDrill(const [_qc, _ah], _trump);

    // Then
    expect(drill.current, _qc);
  });

  test('calling a trump card trump is right', () {
    // Given
    final drill = TrumpFailDrill(const [_qc], _trump);

    // When
    final isRight = drill.answer(isTrump: true);

    // Then
    expect(isRight, isTrue);
  });

  test('calling a fail card trump is wrong and counts a mistake', () {
    // Given
    final drill = TrumpFailDrill(const [_ah], _trump);

    // When
    final isRight = drill.answer(isTrump: true);

    // Then
    expect((isRight, drill.mistakes), (false, 1));
  });

  test('calling a fail card fail is right', () {
    // Given
    final drill = TrumpFailDrill(const [_ah], _trump);

    // When
    final isRight = drill.answer(isTrump: false);

    // Then
    expect((isRight, drill.mistakes), (true, 0));
  });

  test('every answer moves on to the next card', () {
    // Given
    final drill = TrumpFailDrill(const [_qc, _ah], _trump);

    // When
    drill.answer(isTrump: false);

    // Then
    expect((drill.current, drill.remaining), (_ah, 1));
  });

  test('the drill ends after the last card', () {
    // Given
    final drill = TrumpFailDrill(const [_qc], _trump);

    // When
    drill.answer(isTrump: true);

    // Then
    expect((drill.current, drill.remaining), (null, 0));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = TrumpFailDrill(const [_qc], _trump);
    drill.answer(isTrump: true);

    // When
    final isRight = drill.answer(isTrump: false);

    // Then
    expect((isRight, drill.mistakes), (false, 0));
  });
}
