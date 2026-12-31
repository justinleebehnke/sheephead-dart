import '../../card.dart';

/// What playing a decision out many ways found.
class ThoughtResultDto {
  const ThoughtResultDto({
    required this.best,
    required this.deals,
    required this.isClose,
    required this.pointsAhead,
    this.rival,
  });

  final Card best;
  final int deals;

  /// The card compared with: the hint's, or when that is [best], the
  /// runner-up.
  final Card? rival;

  /// Points a hand [best] came out ahead of [rival].
  final double pointsAhead;

  /// The lead is small enough to be the luck of the deals tried.
  final bool isClose;
}
