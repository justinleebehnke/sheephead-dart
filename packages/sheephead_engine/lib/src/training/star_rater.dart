import 'star_rater.interface.dart';

class StarRater implements IStarRater {
  const StarRater(this._limit);

  final Duration _limit;

  @override
  int stars({required int mistakes, required Duration elapsed}) {
    if (mistakes > 0) return 1;
    return elapsed <= _limit ? 3 : 2;
  }
}
