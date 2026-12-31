import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

void main() {
  final config = GameConfig.spitzer4();
  const trump = TrumpEvaluator(TrumpOrders.spitzer);
  final judge = BuryJudge(config, trump, PickCounter(config, trump));

  test('burying a higher trump scores worse than burying a lower one', () {
    // Given
    final hand = cards('QC QS JH 9D 8D 7D AH KS');

    // When
    final high = judge.score(cards('QS AH'), hand);
    final low = judge.score(cards('8D AH'), hand);

    // Then
    expect(high, lessThan(low));
  });

  test('the chop line by seat: 31, 33, 32, 31', () {
    // Then
    expect(
      [for (var seat = 0; seat < 4; seat++) judge.chopNeed(seat)],
      [31, 33, 32, 31],
    );
  });

  test('a seat past the last uses the last seat\'s line', () {
    // Then
    expect(
      BuryJudge(
        config,
        trump,
        PickCounter(config, trump),
        chopCounts: const [30, 31, 32, 34],
      ).chopNeed(4),
      34,
    );
  });

  group('the weakest cards that do nearly the same work', () {
    test('are only ever cards in the hand', () {
      // Given: the 9♦ and 8♦ are lower than the K♦, but someone else's
      final hand = cards('QC QS QH JC AD 10D KD KC');

      // When
      final weakest = judge.weakest(cards('AD KC'), hand);

      // Then
      expect(weakest, cards('KD KC'));
    });

    test('are two different cards when both come from one run', () {
      // Given
      final hand = cards('QC 7D QS QH QD JC JS JH');

      // When
      final weakest = judge.weakest(cards('QD JH'), hand);

      // Then
      expect(weakest, cards('JS JH'));
    });

    test('never include the J♦', () {
      // Given
      final hand = cards('QC 7D QS QD JC JS JH JD');

      // When
      final weakest = judge.weakest(cards('QD'), hand);

      // Then
      expect(weakest, cards('JH'));
    });
  });
}
