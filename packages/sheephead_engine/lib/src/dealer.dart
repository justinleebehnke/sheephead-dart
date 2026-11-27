import 'card.dart';
import 'dealer.interface.dart';
import 'event.dart';
import 'game_config.dart';
import 'shuffler.interface.dart';

class Dealer implements IDealer {
  const Dealer(this._config, this._shuffler);

  final GameConfig _config;
  final IShuffler _shuffler;

  @override
  HandDealtEvent deal({required int dealerIndex}) {
    final cards = _shuffler.shuffle(_config.deckComposition.cards);
    final blindStart = _config.playerCount * _config.handSize;
    return HandDealtEvent(
      hands: [
        for (var seat = 0; seat < _config.playerCount; seat++)
          List<Card>.unmodifiable(
            cards.sublist(
              seat * _config.handSize,
              (seat + 1) * _config.handSize,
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
