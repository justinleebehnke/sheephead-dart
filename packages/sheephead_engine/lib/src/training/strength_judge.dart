import '../card.dart';
import '../trump_evaluator.interface.dart';
import 'strength_judge.interface.dart';

class StrengthJudge implements IStrengthJudge {
  const StrengthJudge(this._trump);

  final ITrumpEvaluator _trump;

  @override
  Card? stronger(Card a, Card b) {
    final ta = _trump.trumpRank(a);
    final tb = _trump.trumpRank(b);
    if (ta != null || tb != null) return (ta ?? -1) > (tb ?? -1) ? a : b;
    if (a.suit != b.suit) return null;
    return _trump.failRank(a) > _trump.failRank(b) ? a : b;
  }
}
