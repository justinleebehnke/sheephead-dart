/// What the passes so far suggest about the blind.
class BlindEstimateDto {
  const BlindEstimateDto({
    required this.partnerCardChance,
    required this.expectedTrump,
    required this.chanceOfTwoTrump,
  });

  /// The chance the partner card is in the blind, forcing a picker alone.
  final double partnerCardChance;

  /// How many trump the blind holds, on average.
  final double expectedTrump;
  final double chanceOfTwoTrump;
}
