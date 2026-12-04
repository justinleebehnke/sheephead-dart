import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

void main() {
  test('a daily hand is played alone: one hand, no doubles from the cut, '
      'and a hand everyone passes is thrown out and redealt', () {
    // When
    final config = GameConfig.daily();

    // Then
    expect(config.handsPerGame, 1);
    expect(config.roundOfDoublesCutCard, isNull);
    expect(config.allPass, AllPassRule.redeal);
  });

  test('otherwise a daily hand is the house game', () {
    // When
    final config = GameConfig.daily();

    // Then
    expect(config.seatCount, 4);
    expect(config.trumpOrder, TrumpOrders.spitzer);
    expect(config.isStealTheBlindEnabled, isTrue);
  });
}
