/// The settlement of one finished hand.
class HandOutcome {
  const HandOutcome({
    required this.points,
    required this.pickingSideCardPoints,
    required this.isNoTrickPenalty,
  });

  /// By seat. Always sums to zero.
  final List<int> points;
  final int pickingSideCardPoints;
  final bool isNoTrickPenalty;
}
