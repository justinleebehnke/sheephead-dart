import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

const _judge = StrengthJudge(TrumpEvaluator(TrumpOrders.spitzer));
const _qc = Card(Suit.clubs, Rank.queen);
const _sevenD = Card(Suit.diamonds, Rank.seven);
const _eightD = Card(Suit.diamonds, Rank.eight);
const _ac = Card(Suit.clubs, Rank.ace);
const _as = Card(Suit.spades, Rank.ace);
const _tenC = Card(Suit.clubs, Rank.ten);
const _kc = Card(Suit.clubs, Rank.king);

void main() {
  test('the higher trump is stronger', () {
    // Then
    expect(_judge.stronger(_sevenD, _qc), _qc);
  });

  test('the 7 of diamonds beats the queen of spades', () {
    // Then
    expect(
      _judge.stronger(const Card(Suit.spades, Rank.queen), _sevenD),
      _sevenD,
    );
  });

  test('the lowest trump beats the best fail card', () {
    // Then
    expect(_judge.stronger(_ac, _eightD), _eightD);
  });

  test('a ten beats a king of the same suit', () {
    // Then
    expect(_judge.stronger(_kc, _tenC), _tenC);
  });

  test('fail cards of different suits have no answer without a lead', () {
    // Then
    expect(_judge.stronger(_ac, _as), isNull);
  });
}
