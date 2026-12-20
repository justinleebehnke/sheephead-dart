import 'dart:math';

import 'elo_rater.interface.dart';

/// Elo over every pair at the table (Epic K.7d): each player is scored 1
/// for each player placed below them, ½ for a tie, 0 above, against the
/// chance the ratings gave them, and moves by [_k] shared over the others.
class EloRater implements IEloRater {
  const EloRater();

  /// The most one match can move a rating.
  static const _k = 32.0;

  @override
  List<double> rate(List<double> ratings, List<int> places) {
    final n = ratings.length;
    return [
      for (var i = 0; i < n; i++)
        ratings[i] +
            _k /
                (n - 1) *
                [
                  for (var j = 0; j < n; j++)
                    if (j != i)
                      _score(places[i], places[j]) -
                          _expected(ratings[i], ratings[j]),
                ].fold(0.0, (a, b) => a + b),
    ];
  }

  double _score(int mine, int theirs) => mine < theirs
      ? 1
      : mine == theirs
      ? 0.5
      : 0;

  double _expected(double mine, double theirs) =>
      1 / (1 + pow(10, (theirs - mine) / 400));
}
