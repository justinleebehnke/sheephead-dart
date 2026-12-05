import '../card.dart';
import 'pair_drill.interface.dart';
import 'strength_judge.interface.dart';

class PairDrill implements IPairDrill {
  PairDrill(this._pairs, this._judge);

  final List<(Card, Card)> _pairs;
  final IStrengthJudge _judge;
  int _next = 0;
  int _mistakes = 0;

  @override
  (Card, Card)? get current => _next < _pairs.length ? _pairs[_next] : null;

  @override
  int get remaining => _pairs.length - _next;

  @override
  int get mistakes => _mistakes;

  @override
  bool answer(Card chosen) {
    final pair = current;
    if (pair == null) return false;
    _next++;
    final isRight = _judge.stronger(pair.$1, pair.$2) == chosen;
    if (!isRight) _mistakes++;
    return isRight;
  }
}
