import 'event.dart';

abstract interface class IDealer {
  /// Shuffles and deals a fresh hand for the given dealer.
  HandDealtEvent deal({required int dealerIndex});
}
