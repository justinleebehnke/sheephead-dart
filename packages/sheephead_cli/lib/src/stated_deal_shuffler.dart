import 'package:sheephead_engine/sheephead_engine.dart';

/// A deliberate test hook at the edge: the first "shuffle" returns a stated
/// order, so a scenario can say exactly who holds what. Every later shuffle
/// is a real one.
class StatedDealShuffler implements IShuffler {
  StatedDealShuffler(this._statedOrder, this._fallback);

  final List<Card> _statedOrder;
  final IShuffler _fallback;
  bool _isUsed = false;

  @override
  List<T> shuffle<T>(List<T> items) {
    if (_isUsed) return _fallback.shuffle(items);
    _isUsed = true;
    if (_statedOrder.length != items.length ||
        !_statedOrder.toSet().containsAll(items)) {
      throw ArgumentError(
        'A stated deal must list each of the ${items.length} cards in the '
        'deck exactly once; got ${_statedOrder.length} '
        '(${_statedOrder.toSet().length} distinct).',
      );
    }
    return _statedOrder.cast<T>();
  }
}
