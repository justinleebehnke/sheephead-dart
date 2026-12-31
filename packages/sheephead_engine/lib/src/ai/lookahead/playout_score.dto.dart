/// How one imagined ending turned out for the player thinking.
class PlayoutScoreDto {
  const PlayoutScoreDto({required this.points, required this.cardPoints});

  /// Points won or lost on the hand.
  final int points;

  /// Card points their side took.
  final int cardPoints;
}
