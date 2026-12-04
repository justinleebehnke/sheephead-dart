/// How players of different strengths score one seat of one hand, each
/// against the rules AI in the other seats.
class HandAnalysisDto {
  const HandAnalysisDto({
    required this.ai,
    required this.strong,
    required this.novice,
    required this.noviceSpread,
    required this.best,
  });

  /// The rules AI's score in the seat.
  final int ai;

  /// The strongest AI's score in the seat.
  final int strong;

  /// A novice's average score in the seat, and how widely novices' scores
  /// spread around it (their standard deviation): a wide spread is luck.
  final double novice;
  final double noviceSpread;

  /// The best score any of these players reached.
  final int best;
}
