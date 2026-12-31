import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:test/test.dart';

import '../support/cards.dart';
import '../support/trick_view.dart';

const _trump = TrumpEvaluator(TrumpOrders.spitzer);

HandSoFarDto? _read(PlayerViewDto view) => HandSoFarReader(
  GameConfig.spitzer4(),
  const CardValues(_trump, TrickResolver(_trump)),
).read(view);

void main() {
  test('seats run in playing order from the player, whatever their ids', () {
    // When
    final so = _read(trickView(hand: 'QC AS', ids: const [4, 1, 2, 3]))!;

    // Then
    expect([for (final p in so.players) p.value], [4, 1, 2, 3]);
  });

  test('unseen cards leave out the hand, everything played and a known '
      'bury', () {
    // When
    final so = _read(
      trickView(
        hand: 'QC AS',
        picker: 0,
        bury: '10S KS',
        history: ['9C KC AC 10C'],
        trick: '9H',
      ),
    )!;

    // Then
    expect(so.unseen, hasLength(26 - 2 - 2 - 4 - 1));
    expect(so.unseen, isNot(contains(card('10S'))));
    expect(so.unseen, isNot(contains(card('9H'))));
  });

  test('a player who has played to this trick holds one card fewer', () {
    // When: the right player has led, five tricks to go
    final so = _read(
      trickView(hand: 'QC AS KH 9H 9S', history: ['9C KC AC 10C'], trick: 'KS'),
    )!;

    // Then
    expect(so.cardsHeld, [0, 5, 5, 4]);
  });

  test('a player who threw another suit has shown out of the one led', () {
    // When: the left player trumped the clubs led by the viewer
    final so = _read(trickView(hand: 'QC AS', history: ['9C 8D AC 10C']))!;

    // Then
    expect(so.shownOutOf[1], [Suit.clubs]);
    expect(so.shownOutOf[2], isEmpty);
    expect(so.shownOutOfTrump, everyElement(isFalse));
  });

  test('a player who threw fail on a trump lead has shown out of trump', () {
    // When
    final so = _read(trickView(hand: 'QC AS', history: ['9D AC 8D 7D']))!;

    // Then
    expect(so.shownOutOfTrump, [false, true, false, false]);
  });

  test('the hand is settled around a stealer, not the picker', () {
    // When
    final so = _read(trickView(hand: 'QC AS', picker: 1, stealer: 2))!;

    // Then
    expect((so.declarer, so.picker, so.isStolen), (2, 1, true));
  });

  test('remembers who played the partner card', () {
    // When
    final so = _read(trickView(hand: 'QC AS', history: ['9D 8D JD 10D']))!;

    // Then
    expect(so.partnerCardSeat, 2);
  });

  test('has nothing to read in a Leaster', () {
    // When
    final so = _read(trickView(hand: 'QC AS', isLeaster: true));

    // Then
    expect(so, isNull);
  });
}
