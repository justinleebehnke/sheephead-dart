import '../../card.dart';
import '../../game_config.dart';
import '../../shuffler.interface.dart';
import '../principles/card_values.interface.dart';
import 'deal_imaginer.interface.dart';
import 'hand_so_far.dto.dart';
import 'imagined_deal.dto.dart';

/// Nobody is dealt a card of a suit they have shown out of, and the partner
/// card is in the bury exactly when its burying was announced.
class DealImaginer implements IDealImaginer {
  const DealImaginer(this._config, this._values, this._shuffler);

  final GameConfig _config;
  final ICardValues _values;
  final IShuffler _shuffler;

  static const _attempts = 50;

  @override
  ImaginedDealDto? imagine(HandSoFarDto so) {
    for (var i = 0; i < _attempts; i++) {
      final deal = _attempt(so);
      if (deal != null) return deal;
    }
    return null;
  }

  ImaginedDealDto? _attempt(HandSoFarDto so) {
    final partnerCard = _config.partnerCard;
    final cards = _shuffler.shuffle(so.unseen);
    final hands = [for (final _ in so.players) <Card>[]];
    final bury = [...so.knownBury];
    if (so.isPartnerCardBuried && cards.remove(partnerCard)) {
      bury.add(partnerCard);
    }
    for (final card in cards) {
      final places = [
        for (var seat = 1; seat < hands.length; seat++)
          if (hands[seat].length < so.cardsHeld[seat] &&
              _canHold(so, seat, card))
            hands[seat],
        if (bury.length < _config.blindSize && card != partnerCard) bury,
      ];
      if (places.isEmpty) return null;
      _shuffler.shuffle(places).first.add(card);
    }
    return ImaginedDealDto(
      hands: [
        [...so.hand],
        ...hands.skip(1),
      ],
      bury: bury,
    );
  }

  bool _canHold(HandSoFarDto so, int seat, Card card) => _values.isTrump(card)
      ? !so.shownOutOfTrump[seat]
      : !so.shownOutOf[seat].contains(card.suit);
}
