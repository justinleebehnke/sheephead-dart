import 'package:sheephead_engine/sheephead_engine.dart';
import 'package:sheephead_engine/src/seat_order.dart';
import 'package:test/test.dart';

void main() {
  group('four at the table', () {
    final order = SeatOrder(GameConfig.spitzer4());

    test('everyone plays, starting left of the dealer', () {
      // When
      final playing = order.playing(dealer: 2);

      // Then
      expect(playing, [3, 0, 1, 2]);
    });

    test('the dealer is last to pick, and is dealt the last card', () {
      expect(order.last(dealer: 2), 2);
    });

    test('play passes left, round the table', () {
      expect(order.next(3, dealer: 2), 0);
      expect(order.next(2, dealer: 2), 3);
    });
  });

  group('five at the table: the dealer sits', () {
    final order = SeatOrder(GameConfig.spitzer4(seatCount: 5));

    test('the four others play, starting left of the dealer', () {
      // When
      final playing = order.playing(dealer: 2);

      // Then
      expect(playing, [3, 4, 0, 1]);
    });

    test('the dealer sits out', () {
      expect(order.isSittingOut(2, dealer: 2), isTrue);
      expect(order.isSittingOut(1, dealer: 2), isFalse);
    });

    test('the player on the dealer\'s right is last to pick', () {
      expect(order.last(dealer: 2), 1);
      expect(order.last(dealer: 0), 4);
    });

    test('play passes over the sitting dealer', () {
      expect(order.next(1, dealer: 2), 3);
      expect(order.next(4, dealer: 2), 0);
    });
  });

  test('at four, nobody sits out', () {
    expect(
      SeatOrder(GameConfig.spitzer4()).isSittingOut(2, dealer: 2),
      isFalse,
    );
  });
}
