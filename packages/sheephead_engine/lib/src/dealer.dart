import 'card.dart';
import 'dealer.interface.dart';
import 'event.dart';
import 'game_config.dart';
import 'seat_order.interface.dart';
import 'shuffler.interface.dart';

class Dealer implements IDealer {
  const Dealer(this._config, this._shuffler, this._order);

  final GameConfig _config;
  final IShuffler _shuffler;
  final ISeatOrder _order;

  @override
  HandDealtEvent deal({required int dealerIndex}) {
    final cards = _shuffler.shuffle(_config.deckComposition.cards);
    final blindStart = _config.playerCount * _config.handSize;
    // The players' hands come off the deck in seat order; a sitting dealer
    // is dealt nothing.
    var next = 0;
    return HandDealtEvent(
      hands: [
        for (var seat = 0; seat < _config.seatCount; seat++)
          if (_order.isSittingOut(seat, dealer: dealerIndex))
            const <Card>[]
          else
            List<Card>.unmodifiable(
              cards.sublist(
                next * _config.handSize,
                (++next) * _config.handSize,
              ),
            ),
      ],
      blind: List.unmodifiable(
        cards.sublist(blindStart, blindStart + _config.blindSize),
      ),
      dealerIndex: dealerIndex,
    );
  }
}
