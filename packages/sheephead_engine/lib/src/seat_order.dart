import 'game_config.dart';
import 'seat_order.interface.dart';

class SeatOrder implements ISeatOrder {
  const SeatOrder(this._config);

  final GameConfig _config;

  int get _seats => _config.seatCount;

  @override
  List<int> playing({required int dealer}) => [
    for (var offset = 1; offset <= _seats; offset++)
      if (!isSittingOut((dealer + offset) % _seats, dealer: dealer))
        (dealer + offset) % _seats,
  ];

  @override
  bool isSittingOut(int seat, {required int dealer}) =>
      _seats > _config.playerCount && seat == dealer;

  @override
  int next(int seat, {required int dealer}) {
    final after = (seat + 1) % _seats;
    return isSittingOut(after, dealer: dealer) ? (after + 1) % _seats : after;
  }

  @override
  int last({required int dealer}) => playing(dealer: dealer).last;
}
