/// The settlement of one finished hand.
class HandOutcome {
  const HandOutcome({
    required this.points,
    required this.pickingSideCardPoints,
    required this.isNoTrickPenalty,
    this.isTiedHand = false,
  });

  /// By seat. Always sums to zero.
  final List<int> points;
  final int pickingSideCardPoints;
  final bool isNoTrickPenalty;

  /// The hand ended 60/60.
  final bool isTiedHand;
}
