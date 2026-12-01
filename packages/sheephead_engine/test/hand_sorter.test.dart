import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import 'support/cards.dart';

void main() {
  const sorter = HandSorter(TrumpEvaluator(TrumpOrders.spitzer));

  test('trump come first, highest on the left', () {
    // When
    final sorted = sorter.sort(cards('9D JC 7D QC'));

    // Then
    expect(sorted, cards('QC 7D JC 9D'));
  });

  test('then fail suits in club, spade, heart order, highest first', () {
    // When
    final sorted = sorter.sort(cards('9H 9S AH KC 10S AC'));

    // Then
    expect(sorted, cards('AC KC 10S 9S AH 9H'));
  });

  test('a mixed hand: trump, then clubs, spades, hearts', () {
    // When
    final sorted = sorter.sort(cards('KH 8D AS QS 10C JD'));

    // Then
    expect(sorted, cards('QS JD 8D 10C AS KH'));
  });
}
