import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'points_drill.interface.dart';

class PointsDrill implements IPointsDrill {
  PointsDrill(this._deck, this._trump);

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
  bool answer(int points) {
    final card = current;
    if (card == null) return false;
    _next++;
    final isRight = _trump.cardPoints(card) == points;
    if (!isRight) _mistakes++;
    return isRight;
  }
}
