import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';

AdviceDto _write({
  bool isClose = false,
  bool isHint = false,
  int deals = 100,
}) => const ThoughtWriter().write(
  const PlayerId(0),
  ThoughtResultDto(
    best: card('KC'),
    rival: card('JS'),
    deals: deals,
    pointsAhead: 1.26,
    isClose: isClose,
  ),
  isHint: isHint,
);

void main() {
  test('names the card, how it was tried and how far ahead it came', () {
    // When
    final advice = _write();

    // Then
    expect(advice.summary, 'Play the K♣');
    expect(advice.reasons.first, contains('100 ways'));
    expect(
      advice.reasons.last,
      'The K♣ came out 1.3 points a hand ahead of the hint, the J♠.',
    );
  });

  test('calls the runner-up that when the hint was right', () {
    // When
    final advice = _write(isHint: true);

    // Then
    expect(advice.reasons.last, contains('the next best card, the J♠'));
  });

  test('says so when two cards are too close to call', () {
    // When
    final advice = _write(isClose: true);

    // Then
    expect(advice.summary, 'Close call: the K♣ or the J♠');
    expect(advice.reasons.last, contains('too close to call'));
  });

  test('one deal is one way', () {
    // When
    final advice = _write(deals: 1);

    // Then
    expect(advice.reasons.first, contains('1 way,'));
  });
}
