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
  const RankedMatchDto({
    required this.length,
    required this.hands,
    required this.rating,
  });
  final int length;
  final List<RankedHandDto> hands;
  final RankedRatingDto rating;
}

/// A player's rating: points against the AI a hand, over their recent
/// ranked hands.
class RankedRatingDto {
  const RankedRatingDto({
    required this.hands,
    required this.perHand,
    required this.isProvisional,
  });

  /// Hands the rating is over.
  final int hands;
  final double perHand;

  /// Too few hands yet to tell players apart.
  final bool isProvisional;
}

/// One row of the ranked standings: a player's place, name, and average a
/// hand against the AI over that many hands.
class RankedStandingRowDto {
  const RankedStandingRowDto({
    required this.place,
    required this.name,
    required this.hands,
    required this.perHand,
    required this.isMe,
  });
  final int place;
  final String name;
  final int hands;
  final double perHand;
  final bool isMe;
}
