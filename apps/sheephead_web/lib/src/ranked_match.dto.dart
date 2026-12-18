/// One finished ranked hand: the player's points, the AI's from the same
/// seat with the same cards, and the difference (less any penalty for
/// leaving).
class RankedHandDto {
  const RankedHandDto({
    required this.points,
    required this.ai,
    required this.vsAi,
    required this.hasLeft,
  });
  final int points;
  final int ai;
  final int vsAi;

  /// The player left and the computer finished the hand for them.
  final bool hasLeft;
}

/// A ranked match: how many hands it has, and each finished so far.
class RankedMatchDto {
  const RankedMatchDto({required this.length, required this.hands});
  final int length;
  final List<RankedHandDto> hands;
}
