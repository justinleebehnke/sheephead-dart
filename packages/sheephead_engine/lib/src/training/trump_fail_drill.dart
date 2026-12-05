import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'trump_fail_drill.interface.dart';

class TrumpFailDrill implements ITrumpFailDrill {
  TrumpFailDrill(this._deck, this._trump);

  final List<Card> _deck;
  final ITrumpEvaluator _trump;
  int _next = 0;
  int _mistakes = 0;

  @override
  Card? get current => _next < _deck.length ? _deck[_next] : null;

  @override
  int get remaining => _deck.length - _next;

  @override
  int get mistakes => _mistakes;

  @override
  bool answer({required bool isTrump}) {
    final card = current;
    if (card == null) return false;
    _next++;
    final isRight = _trump.isTrump(card) == isTrump;
    if (!isRight) _mistakes++;
    return isRight;
  }
}
