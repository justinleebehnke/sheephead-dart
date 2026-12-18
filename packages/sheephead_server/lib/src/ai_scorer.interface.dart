/// What the AI scores on a stand-alone ranked hand.
abstract interface class IAiScorer {
  /// The AI's points playing [seat] of the hand dealt from [seed], the
  /// computer in every other seat as at the table.
  int aiPoints(int seed, int seat);
}
