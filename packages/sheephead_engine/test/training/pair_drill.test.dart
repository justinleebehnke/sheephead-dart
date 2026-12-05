import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _judge = StrengthJudge(TrumpEvaluator(TrumpOrders.spitzer));
const _tenC = Card(Suit.clubs, Rank.ten);
const _kc = Card(Suit.clubs, Rank.king);
const _qc = Card(Suit.clubs, Rank.queen);

void main() {
  test('the first pair is shown first', () {
    // Given
    final drill = PairDrill(const [(_kc, _tenC)], _judge);

    // Then
    expect(drill.current, (_kc, _tenC));
  });

  test('choosing the stronger card is right and moves on', () {
    // Given
    final drill = PairDrill(const [(_kc, _tenC)], _judge);

    // When
    final isRight = drill.answer(_tenC);

    // Then
    expect((isRight, drill.mistakes, drill.current), (true, 0, null));
  });

  test('choosing the weaker card is a mistake', () {
    // Given
    final drill = PairDrill(const [(_kc, _tenC), (_qc, _kc)], _judge);

    // When
    final isRight = drill.answer(_kc);

    // Then
    expect((isRight, drill.mistakes, drill.remaining), (false, 1, 1));
  });

  test('answering after the end changes nothing', () {
    // Given
    final drill = PairDrill(const <(Card, Card)>[], _judge);

    // When
    final isRight = drill.answer(_kc);

    // Then
    expect((isRight, drill.mistakes), (false, 0));
  });
}
